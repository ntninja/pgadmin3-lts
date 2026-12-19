#!/bin/sh
#
# Make an appbundle self-contained: copy every non-system library that the
# executables in Contents/MacOS and Contents/SharedSupport need into
# Contents/Frameworks and point them at the copies.
#
# Requires dylibbundler (brew install dylibbundler).
#
# The bundle is not signed here: "make install" adds data files after this
# runs. Run sign-bundle.sh once the bundle is complete.

bundle="$1"

if ! test -d "$bundle/Contents/MacOS" ; then
	echo "$bundle is no bundle!" >&2
	exit 1
fi

if ! command -v dylibbundler > /dev/null 2>&1 ; then
	echo "dylibbundler not found (brew install dylibbundler)" >&2
	exit 1
fi

set -e

fw="$bundle/Contents/Frameworks"
mkdir -p "$fw"

# Every Mach-O executable of the bundle (pgAdmin3 and the PostgreSQL tools)
fix_args=""
for exe in "$bundle"/Contents/MacOS/* "$bundle"/Contents/SharedSupport/*; do
	if test -f "$exe" && test -x "$exe" && file "$exe" | grep -q "Mach-O"; then
		echo "Bundling libraries for: $exe"
		fix_args="$fix_args -x $exe"
	fi
done

if test -z "$fix_args"; then
	echo "No executables found in $bundle" >&2
	exit 1
fi

# Libraries referenced through @rpath are looked up in these directories
search_args=""
for dir in /opt/homebrew/lib /usr/local/lib $EXTRA_LIB_DIRS; do
	test -d "$dir" && search_args="$search_args -s $dir"
done

# Both Contents/MacOS and Contents/SharedSupport are one level below
# Contents, so the same relative path reaches Contents/Frameworks.
# shellcheck disable=SC2086
dylibbundler -b -of -cd -ns $fix_args $search_args \
	-d "$fw" -p "@executable_path/../Frameworks/"

echo "App completed: $bundle"
