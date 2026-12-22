#!/bin/sh
#
# Sign a completed appbundle (run after "make install").
#
# Set CODESIGN_IDENTITY to a Developer ID to sign for distribution; the
# default ("-") is an ad-hoc signature, which Apple Silicon requires for any
# executable code to run at all.

bundle="${1:-./pgAdmin3.app}"

if ! test -d "$bundle/Contents/MacOS" ; then
	echo "$bundle is no bundle!" >&2
	exit 1
fi

set -e

fw="$bundle/Contents/Frameworks"

# Record the newest macOS version required by any bundled binary, so
# Finder refuses to launch on an older macOS instead of crashing.
minos=$(
	for f in "$bundle"/Contents/MacOS/* "$bundle"/Contents/SharedSupport/* "$fw"/*; do
		test -f "$f" && file "$f" | grep -q "Mach-O" || continue
		otool -l "$f" | awk '/LC_BUILD_VERSION/ {b=1} b && $1 == "minos" {print $2; exit}
		                     /LC_VERSION_MIN_MACOSX/ {v=1} v && $1 == "version" {print $2; exit}'
	done | sort -t. -k1,1n -k2,2n -k3,3n | tail -1
)
if test -n "$minos"; then
	echo "Minimum macOS version: $minos"
	/usr/libexec/PlistBuddy -c "Set :LSMinimumSystemVersion $minos" "$bundle/Contents/Info.plist"
fi

# Rewriting install names (complete-bundle.sh) invalidated any existing
# signatures: sign every library and executable, then the bundle itself.
identity="${CODESIGN_IDENTITY:--}"
find "$fw" -type f -name "*.dylib" -exec codesign --force --sign "$identity" {} \;
for exe in "$bundle"/Contents/SharedSupport/*; do
	if test -f "$exe" && test -x "$exe" && file "$exe" | grep -q "Mach-O"; then
		codesign --force --sign "$identity" "$exe"
	fi
done
codesign --force --sign "$identity" "$bundle"
codesign --verify --strict --verbose=2 "$bundle"

echo "Bundle signed: $bundle"
