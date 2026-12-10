#!/bin/zsh
# Builds Peek.app from the Xcode project, sandboxed exactly like the App Store version,
# signed to run on this Mac only. (App Store uploads go through Xcode: Product → Archive.)
#   ./build.sh        build only
#   ./build.sh run    build, quit any running copy, and open the new one
set -euo pipefail
cd "${0:A:h}"
mkdir -p build
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

xcodebuild -project Peek.xcodeproj -scheme Peek -configuration Release -derivedDataPath build/DerivedData -destination 'generic/platform=macOS' \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= -quiet build \
  2>build/xcodebuild.log || { cat build/xcodebuild.log; exit 1; }  # Xcode's log only if it fails
rm -rf build/Peek.app
cp -R build/DerivedData/Build/Products/Release/Peek.app build/Peek.app
echo "Built build/Peek.app"

if [[ "${1:-}" == run ]]; then
  pkill -x Peek 2>/dev/null || true
  while pgrep -x Peek >/dev/null; do sleep 0.1; done  # wait for the old copy to quit
  sleep 0.5
  open build/Peek.app 2>/dev/null || { sleep 1; open build/Peek.app; }  # Launch Services can lag behind a quit
fi
