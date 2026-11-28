#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
fixture=$(mktemp -d "$PWD/build/qdir-volume.XXXXXX")
mkdir "$fixture/mount"
hdiutil create -quiet -size 64m -fs HFS+ -volname QDirFixture "$fixture/fixture.dmg"
hdiutil attach -quiet -nobrowse -mountpoint "$fixture/mount" "$fixture/fixture.dmg"
trap 'hdiutil detach -quiet "$fixture/mount"' EXIT
touch "$fixture/mount/.qdir-test-fixture"
if [[ "${1:-}" == "--all" ]]; then
    TEST_RUNNER_QDIR_TEST_VOLUME="$fixture/mount" ./scripts/test.sh
else
    TEST_RUNNER_QDIR_TEST_VOLUME="$fixture/mount" ./scripts/test.sh -only-testing:QDirTests/QDirTests/testCrossVolumeRegularFile
fi
