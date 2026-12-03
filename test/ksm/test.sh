#!/bin/bash

# This test file will be executed against an auto-generated devcontainer.json that
# includes the 'ksm' Feature with no options.
#
# For more information, see: https://github.com/devcontainers/cli/blob/main/docs/features/test.md
#
# Eg:
# {
#    "image": "<..some-base-image...>",
#    "features": {
#      "ksm": {}
#    },
#    "remoteUser": "root"
# }
#
# Thus, the value of all options will fall back to the default value in
# the Feature's 'devcontainer-feature.json'.
#
# This test can be run with the following command:
#
#    devcontainer features test \
#                   --features ksm   \
#                   --remote-user root \
#                   --skip-scenarios   \
#                   --base-image mcr.microsoft.com/devcontainers/base:ubuntu \
#                   /path/to/this/repo

set -e

# Optional: Import test library bundled with the devcontainer CLI
# See https://github.com/devcontainers/cli/blob/HEAD/docs/features/test.md#dev-container-features-test-lib
# Provides the 'check' and 'reportResults' commands.
source dev-container-features-test-lib

# Feature-specific tests
# The 'check' command comes from the dev-container-features-test-lib. Syntax is...
# check <LABEL> <cmd> [args...]

# Verify the KSM CLI is installed and accessible
check "ksm cli installed" bash -c "ksm version"

fixtures="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fixtures"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
base64 -w0 "$fixtures/ksm-config.json" > "$work_dir/ksm-config.b64"
echo "not a Keeper configuration" > "$work_dir/invalid"

check "ksm loads a JSON configuration file" bash -o pipefail -c \
    'cd /tmp && env -u KSM_CONFIG KSM_CONFIG_FILE="$1" ksm profile export --plain --file-format json | grep -q feature-test.keepersecurity.invalid' \
    _ "$fixtures/ksm-config.json"
check "ksm loads a base64 configuration file" bash -o pipefail -c \
    'cd /tmp && env -u KSM_CONFIG KSM_CONFIG_FILE="$1" ksm profile export --plain --file-format json | grep -q feature-test.keepersecurity.invalid' \
    _ "$work_dir/ksm-config.b64"
check "ksm rejects an invalid configuration file" bash -c \
    '! env -u KSM_CONFIG KSM_CONFIG_FILE="$1" ksm profile list > "$2" 2>&1 && grep -q "Error: Cannot load Keeper configuration file" "$2"' \
    _ "$work_dir/invalid" "$work_dir/log"

check "entrypoint forwards container command" bash -c \
    'test "$(env -u KSM_CONFIG KSM_CONFIG_FILE="$1" /usr/local/share/ksm/entry-point.sh echo started 2>&1)" = started' \
    _ "$fixtures/ksm-config.json"
check "no build-time credential export" test ! -e /etc/profile.d/ksm-config.sh

check "entrypoint warns on missing configuration and still starts" bash -c \
    'env -u KSM_CONFIG KSM_CONFIG_FILE=/nonexistent/ksm-config.json /usr/local/share/ksm/entry-point.sh echo started > "$1" 2>&1
     grep -q "Warning: Cannot read Keeper configuration" "$1" && grep -q "^started$" "$1"' _ "$work_dir/log"

# Report results
# If any of the checks above exited with a non-zero exit code, the test will fail.
reportResults
