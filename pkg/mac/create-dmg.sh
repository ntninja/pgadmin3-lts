#!/bin/sh
#
# Create a compressed disk image containing the appbundle and a link to
# /Applications, for drag-and-drop installation.
#
# Usage: create-dmg.sh [image] [bundle]

DMG_IMAGE="${1:-./pgAdmin3.dmg}"
DMG_SOURCE="${2:-./pgAdmin3.app}"
DMG_NAME=pgAdmin3
HDIUTIL=/usr/bin/hdiutil

DMG_DIR=$DMG_IMAGE.src

if ! test -d "$DMG_SOURCE"; then
	echo "$DMG_SOURCE not found" >&2
	exit 1
fi

if test -e "$DMG_DIR"; then
	echo "Directory $DMG_DIR already exists. Please delete it manually." >&2
	exit 1
fi

echo "Cleaning up"
rm -f "$DMG_IMAGE" || exit 1
mkdir "$DMG_DIR" || exit 1

echo "Copying data into temporary directory"
# ditto keeps the code signatures and extended attributes intact
/usr/bin/ditto "$DMG_SOURCE" "$DMG_DIR/$(basename "$DMG_SOURCE")" || exit 1
ln -s /Applications "$DMG_DIR/Applications" || exit 1

echo "Creating image"
$HDIUTIL create -quiet -srcfolder "$DMG_DIR" -format UDZO -fs HFS+ -volname "$DMG_NAME" -ov "$DMG_IMAGE" || exit 1
rm -rf "$DMG_DIR" || exit 1

echo "Image created: $DMG_IMAGE"
