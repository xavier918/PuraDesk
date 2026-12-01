#!/bin/sh
set -eu
repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
swift test --package-path "$repo_dir/macos/PuraDeskHost"
swift run --package-path "$repo_dir/macos/PuraDeskHost" puradesk-host --self-test
echo "HarmonyOS build: skipped (requires DevEco Studio/HarmonyOS SDK); see docs/VALIDATION.md"
