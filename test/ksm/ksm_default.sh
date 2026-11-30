#!/bin/bash

# This test file will be executed against one of the scenarios devcontainer.json test that
# includes the 'ksm' feature with default options.

set -e

bash "$(dirname "${BASH_SOURCE[0]}")/test.sh"

source dev-container-features-test-lib

check "mounted active profile is usable without KSM_CONFIG" bash -o pipefail -c \
    'cd /tmp && env -u KSM_CONFIG ksm profile list | grep -q feature-test'
check "Keeper configuration is read-only" bash -c \
    'test -r /mnt/keeper/keeper.ini && ! touch /mnt/keeper/.ksm-write-test'
check "entrypoint starts without warning with mounted configuration" bash -c \
    'test "$(/usr/local/share/ksm/entry-point.sh echo started 2>&1)" = started'

reportResults
