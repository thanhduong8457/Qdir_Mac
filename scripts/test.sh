#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project QDir.xcodeproj -scheme QDir -configuration Debug -derivedDataPath build -destination "platform=macOS,arch=$(uname -m)" -parallel-testing-enabled NO test "$@"
