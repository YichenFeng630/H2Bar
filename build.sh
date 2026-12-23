#!/bin/zsh
# Builds build/H2Bar.app. Needs only the Command Line Tools.
set -euo pipefail
cd "${0:A:h}"

app=build/H2Bar.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp -R Resources/ "$app/Contents/Resources/"
swiftc -O -swift-version 5 -target arm64-apple-macos14.0 \
    Sources/*.swift -o "$app/Contents/MacOS/H2Bar"
codesign --force --sign - "$app"
echo "Built $PWD/$app"
