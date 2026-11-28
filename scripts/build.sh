#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project QDir.xcodeproj -scheme QDir -destination generic/platform=macOS -configuration Release -derivedDataPath build ONLY_ACTIVE_ARCH=NO 'ARCHS=arm64 x86_64' CODE_SIGN_IDENTITY=- build
