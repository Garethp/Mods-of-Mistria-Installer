#!/usr/bin/env bash
# Wraps a published macOS GUI executable in an app bundle and zips it, so the
# download opens from Finder like any other app. Run it on macOS.
#
# Usage: bundle-app.sh <published executable> <version> <output zip>
set -euo pipefail

executable="$1"
version="$2"
output="$3"

here="$(cd "$(dirname "$0")" && pwd)"
lang="$here/../../ModsOfMistriaInstallerLib/Lang"

# The app's name in one language, read from the GUI's own window title string.
title_of() {
    sed -n '/name="GUIApplicationTitle"/{n;s:.*<value>\(.*\)</value>.*:\1:p;}' "$1"
}

name="$(basename "$executable")"
title="$(title_of "$lang/Resources.resx")"
if [ -z "$title" ]; then
    echo "bundle-app.sh: no GUIApplicationTitle in $lang/Resources.resx" >&2
    exit 1
fi

work="$(mktemp -d)"
app="$work/$title.app"

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$executable" "$app/Contents/MacOS/$name"
chmod +x "$app/Contents/MacOS/$name"
cp "$here/icon.icns" "$app/Contents/Resources/icon.icns"
sed -e "s/@EXECUTABLE@/$name/g" -e "s/@VERSION@/$version/g" -e "s/@NAME@/$title/g" \
    "$here/Info.plist" > "$app/Contents/Info.plist"

# The Dock and Finder show the bundle's name. An InfoPlist.strings per
# translation gives that name in the user's language, as the title bar has it.
for resx in "$lang"/Resources*.resx; do
    translated="$(title_of "$resx")"
    [ -n "$translated" ] || continue

    code="$(basename "$resx" .resx)"
    code="${code#Resources}"
    code="${code#.}"
    region="$(echo "${code:-en}" | awk -F- '{ print (NF > 1) ? $1 "-" toupper($2) : $1 }')"

    mkdir -p "$app/Contents/Resources/$region.lproj"
    cat > "$app/Contents/Resources/$region.lproj/InfoPlist.strings" <<STRINGS
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>$translated</string>
    <key>CFBundleDisplayName</key>
    <string>$translated</string>
</dict>
</plist>
STRINGS
    plutil -convert binary1 "$app/Contents/Resources/$region.lproj/InfoPlist.strings"
done

# Apple Silicon refuses to run unsigned code, so the bundle gets an ad hoc
# signature. It names no developer, and Gatekeeper still asks on first open.
codesign --force --sign - "$app"

# ditto keeps the execute bit and the signature inside the zip.
rm -f "$output"
ditto -c -k --keepParent "$app" "$output"
rm -rf "$work"
