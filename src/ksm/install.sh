#!/bin/sh
set -e

echo "Activating feature 'ksm'"

VERSION=${VERSION:-latest}
SECRETS=${SECRETS:-}
CONFIGFILE=${CONFIGFILE:-/mnt/keeper/ksm-config.json}

case "$CONFIGFILE" in
    /*) ;;
    *)
        echo "Error: 'configFile' must be an absolute path inside the container, got: $CONFIGFILE" >&2
        exit 1
        ;;
esac

echo "KSM CLI version to install: $VERSION"
echo "Keeper configuration file: $CONFIGFILE"
if [ -n "$SECRETS" ]; then
    echo "SECRETS found: $SECRETS"
else
    echo "DEBUG: SECRETS is empty or not set"
fi

# The 'install.sh' entrypoint script is always executed as the root user.
#
# These following environment variables are passed in by the dev container CLI.
# These may be useful in instances where the context of the final
# remoteUser or containerUser is useful.
# For more details, see https://containers.dev/implementors/features#user-env-var
echo "The effective dev container remoteUser is '$_REMOTE_USER'"
echo "The effective dev container remoteUser's home directory is '$_REMOTE_USER_HOME'"

echo "The effective dev container containerUser is '$_CONTAINER_USER'"
echo "The effective dev container containerUser's home directory is '$_CONTAINER_USER_HOME'"

# Install into a dedicated virtualenv: the system Python is "externally managed" (PEP 668) on
# Ubuntu 24.04+/Debian 12+, and the KSM CLI pulls a newer pip that cannot replace Debian's own.
KSM_VENV="/usr/local/share/ksm/venv"

if ! command -v python3 > /dev/null 2>&1 || ! python3 -c "import ensurepip, venv" > /dev/null 2>&1; then
    echo "Installing python3-venv..."
    apt-get update -y
    apt-get install -y --no-install-recommends python3 python3-venv
fi

python3 -m venv "$KSM_VENV"
"$KSM_VENV/bin/pip" install --no-cache-dir --upgrade pip

install_with_pip3() {
    "$KSM_VENV/bin/pip" install --no-cache-dir "$1"
}

# Install the Keeper Secrets Manager CLI
if [ "$VERSION" = "latest" ]; then
    echo "Installing latest version of keeper-secrets-manager-cli..."
    install_with_pip3 "keeper-secrets-manager-cli"
else
    echo "Installing keeper-secrets-manager-cli==${VERSION}..."
    install_with_pip3 "keeper-secrets-manager-cli==${VERSION}"
fi

install_with_pip3 "json-repair"

echo "KSM CLI installed successfully."

# Keeper credentials are only available through the runtime bind mount: only the location of the
# configuration file is stored in the image, as data so that any path can be used without quoting issues.
mkdir -p /usr/local/share/ksm
printf '%s\n' "$CONFIGFILE" > /usr/local/share/ksm/config-file-path
chmod 644 /usr/local/share/ksm/config-file-path

# 'ksm' is a wrapper that hands the configuration file to the CLI in memory, for that process only.
rm -f /usr/local/bin/ksm
cat > /usr/local/bin/ksm << 'EOF'
#!/usr/local/share/ksm/venv/bin/python
import base64
import json
import os
import sys

KSM_CLI = "/usr/local/share/ksm/venv/bin/ksm"
CONFIG_FILE_PATH = "/usr/local/share/ksm/config-file-path"


def config_file():
    path = os.environ.get("KSM_CONFIG_FILE")
    if not path:
        with open(CONFIG_FILE_PATH, encoding="utf-8") as f:
            path = f.read().rstrip("\n")
    return path


def load_config(path):
    with open(path, encoding="utf-8-sig") as f:
        content = f.read().strip()
    if not content.startswith("{"):
        encoded = "".join(content.split())
        content = base64.urlsafe_b64decode(encoded + "=" * (-len(encoded) % 4)).decode("utf-8")
    if not isinstance(json.loads(content), dict):
        raise ValueError("not a JSON object")
    # Base64-encoded JSON is the only form accepted by every version of the CLI.
    return base64.b64encode(content.encode("utf-8")).decode("ascii")


def main():
    path = config_file()
    # Without a configuration file, the CLI falls back to its own lookup (KSM_INI_FILE, KSM_TOKEN, ...).
    if not os.environ.get("KSM_CONFIG") and os.path.exists(path):
        try:
            os.environ["KSM_CONFIG"] = load_config(path)
        except (OSError, ValueError) as e:
            sys.exit(
                f"Error: Cannot load Keeper configuration file '{path}': "
                f"expected readable JSON or base64-encoded JSON ({e})."
            )
    os.execv(KSM_CLI, [KSM_CLI] + sys.argv[1:])


if __name__ == "__main__":
    main()
EOF
chmod 755 /usr/local/bin/ksm

cat > /usr/local/share/ksm/entry-point.sh << 'EOF'
#!/bin/sh
set -e

config_file="${KSM_CONFIG_FILE:-$(cat /usr/local/share/ksm/config-file-path)}"
if [ -z "${KSM_CONFIG:-}" ] && { [ ! -f "$config_file" ] || [ ! -r "$config_file" ]; }; then
    echo "Warning: Cannot read Keeper configuration file '$config_file'. Mount a JSON or base64 configuration file readable by the container user at this path, or set the 'configFile' option or KSM_CONFIG_FILE to its location." >&2
fi

exec "$@"
EOF
chmod 755 /usr/local/share/ksm/entry-point.sh

# Set up Keeper Secrets initialization if provided
if [ -n "$SECRETS" ]; then
    echo "Setting up Keeper Secrets initialization..."
    KSM_INIT_DIR="/usr/local/bin"
    KSM_INIT_SCRIPT="${KSM_INIT_DIR}/ksm-init-secrets.py"
    
    cat > "${KSM_INIT_SCRIPT}" << PYSCRIPT
#!${KSM_VENV}/bin/python
from json_repair import repair_json
import json
import subprocess
import os
import sys
import shlex

# Secrets configuration is baked in at container build time
keeper_secrets_json = """$SECRETS"""

try:
    secrets = json.loads(repair_json(keeper_secrets_json))
except json.JSONDecodeError as e:
    print(f"echo 'Error: Invalid JSON in SECRETS: {e}' >&2")
    sys.exit(1)

for env_var_name, secret_ref in secrets.items():
    try:
        if not isinstance(secret_ref, str):
            print(f"echo 'Error: Secret reference for {env_var_name} must be a string, got {type(secret_ref).__name__}' >&2")
            continue
        
        # Parse "keeper/uid/field" format
        if not secret_ref.startswith('keeper/'):
            print(f"echo 'Error: Secret reference for {env_var_name} must start with keeper/, got: {secret_ref}' >&2")
            continue
        
        parts = secret_ref.split('/')
        if len(parts) != 3:
            print(f"echo 'Error: Invalid secret reference format for {env_var_name}: {secret_ref}. Expected keeper/uid/field' >&2")
            continue
        
        uid = parts[1]
        field = parts[2]
        
        if not uid or not field:
            print(f"echo 'Error: Missing uid or field in reference for {env_var_name}' >&2")
            continue
        
        result = subprocess.run(
            ['ksm', 'secret', 'get', '--uid', uid, '--field', field],
            capture_output=True,
            text=True,
            timeout=10
        )
        
        if result.returncode == 0:
            secret_value = shlex.quote(result.stdout.strip())
            print(f"export {env_var_name}={secret_value}")
            print(f"echo 'Initialized {env_var_name} from Keeper Secrets' >&2")
        else:
            print(f"echo 'Error: Failed to fetch {env_var_name}: {result.stderr}' >&2")
    except subprocess.TimeoutExpired:
        print(f"echo 'Error: Timeout fetching {env_var_name}' >&2")
    except Exception as e:
        print(f"echo 'Error: {e}' >&2")
PYSCRIPT
    
    chmod +x "${KSM_INIT_SCRIPT}"

    # Add sourcing of the wrapper to the profile
    KSM_PROFILE_DIR="/etc/profile.d"
    KSM_PROFILE_FILE="${KSM_PROFILE_DIR}/ksm-secrets.sh"
    
    mkdir -p "${KSM_PROFILE_DIR}"
    
    cat > "${KSM_PROFILE_FILE}" << 'EOF'
# Initialize Keeper Secrets if SECRETS environment variable is set
eval "$(/usr/local/bin/ksm-init-secrets.py)"
EOF
    
    chmod 644 "${KSM_PROFILE_FILE}"
    echo "Keeper Secrets initialization script has been set up."
else
    echo "Note: No Keeper Secrets were specified for initialization."
fi
