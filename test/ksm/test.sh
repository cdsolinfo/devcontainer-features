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

check "entrypoint forwards container command" bash -c \
    'test "$(/usr/local/share/ksm/entry-point.sh echo started 2>&1)" = started'
check "mounted active profile is usable without KSM_CONFIG" bash -o pipefail -c \
    'cd /tmp && env -u KSM_CONFIG ksm profile list | grep -q feature-test'
check "Keeper configuration is read-only" bash -c '! touch /mnt/keeper/.ksm-write-test'
check "no build-time credential export" test ! -e /etc/profile.d/ksm-config.sh

missing_config_log=$(mktemp)
trap 'rm -f "$missing_config_log"' EXIT
check "entrypoint warns on missing configuration and still starts" bash -c \
    'KSM_INI_FILE=/nonexistent/keeper.ini /usr/local/share/ksm/entry-point.sh echo started > "$1" 2>&1
     grep -q "Warning: Cannot read Keeper configuration" "$1" && grep -q "^started$" "$1"' _ "$missing_config_log"

# Report results
# If any of the checks above exited with a non-zero exit code, the test will fail.
reportResults
