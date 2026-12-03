#!/bin/bash

# This test file will be executed against one of the scenarios devcontainer.json test that
# includes the 'ksm' feature with the 'configFile' option pointing to a base64 configuration file.

set -e

source dev-container-features-test-lib

check "configFile option locates the base64 configuration" bash -o pipefail -c \
    'cd /tmp && env -u KSM_CONFIG -u KSM_CONFIG_FILE ksm profile export --plain --file-format json | grep -q feature-test.keepersecurity.invalid'
check "entrypoint starts without warning with the configured location" bash -c \
    'test "$(env -u KSM_CONFIG -u KSM_CONFIG_FILE /usr/local/share/ksm/entry-point.sh echo started 2>&1)" = started'

reportResults
