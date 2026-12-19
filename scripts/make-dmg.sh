#!/bin/bash
# Builds the app and packs it into web/downloads/Macoffee.dmg (drag-to-Applications disk image).
set -euo pipefail
cd "$(dirname "$0")/.."

./build.sh

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto dist/Macoffee.app "$STAGE/Macoffee.app"
ln -s /Applications "$STAGE/Applications"

mkdir -p web/downloads
hdiutil create -volname "Macoffee" -srcfolder "$STAGE" -ov -format UDZO -quiet web/downloads/Macoffee.dmg
echo "Built web/downloads/Macoffee.dmg ($(du -h web/downloads/Macoffee.dmg | cut -f1 | tr -d ' '))"
