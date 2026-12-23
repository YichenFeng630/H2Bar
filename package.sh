#!/bin/zsh
# Builds dist/<name>-<version>.dmg with the app, a link to Applications and opening instructions.
# The app is only signed ad hoc, so macOS blocks its first launch until the user allows it.
set -euo pipefail
cd "${0:A:h}"

./build.sh
name=$(plutil -extract CFBundleName raw Info.plist)
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
dmg=dist/$name-$version.dmg

stage=$(mktemp -d)
chmod 755 "$stage"  # becomes the root of the disk image
trap 'rm -r "$stage"' EXIT
ditto "build/$name.app" "$stage/$name.app"
ln -s /Applications "$stage/Applications"
cp packaging/*.txt "$stage/"

mkdir -p dist
hdiutil create -volname "$name" -srcfolder "$stage" -format UDZO -ov -quiet "$dmg"
hdiutil verify -quiet "$dmg"
echo "Packaged $PWD/$dmg ($(du -k "$dmg" | cut -f1) KB)"
shasum -a 256 "$dmg"
