#!/bin/bash
# Builds CyberPath.app into build/ and runs the focus-logic self-test.
set -euo pipefail
cd "$(dirname "$0")"
APP=build/CyberPath.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

# Some Command Line Tools installs keep a stale usr/include/swift/module.modulemap that
# redefines SwiftBridging and breaks every import. Hide it with a VFS overlay instead of
# deleting a system file.
STALE=/Library/Developer/CommandLineTools/usr/include/swift/module.modulemap
OVERLAY_ARGS=()
if [[ -f "$STALE" && -f "$(dirname "$STALE")/bridging.modulemap" ]]; then
  : > build/empty.modulemap
  cat > build/overlay.yaml <<YAML
{ 'version': 0, 'roots': [ { 'name': '$STALE', 'type': 'file', 'external-contents': '$PWD/build/empty.modulemap' } ] }
YAML
  OVERLAY_ARGS=(-vfsoverlay build/overlay.yaml -Xcc -ivfsoverlay -Xcc "$PWD/build/overlay.yaml")
fi

swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macos14.0 ${OVERLAY_ARGS[@]+"${OVERLAY_ARGS[@]}"} \
  Sources/*.swift -o "$APP/Contents/MacOS/CyberPath"
cp Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources" && cp AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign - "$APP"
"$APP/Contents/MacOS/CyberPath" --selftest
echo "Built $APP"
