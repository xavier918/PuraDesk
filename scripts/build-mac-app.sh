#!/bin/sh
set -eu
repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
package="$repo_dir/macos/PuraDeskHost"
node_binary=$(command -v node)
signing_identity=${PURADESK_SIGN_IDENTITY:-}
if [ -z "$signing_identity" ]; then
  signing_identity=$(/usr/bin/security find-identity -v -p codesigning | awk '
    /"Apple Development:/ { identity = $2; count++ }
    END { if (count == 1) print identity }
  ')
fi
signing_identity=${signing_identity:--}
provider=${1:-}
case "$provider" in
  '') ;;
  /*) test -x "$provider" ;;
  *) printf '%s\n' 'Use an absolute executable path for the adaptive display provider.' >&2; exit 1 ;;
esac
swift build --package-path "$package"
bin_dir=$(swift build --package-path "$package" --show-bin-path)
app="$package/.build/PuraDesk.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/puradesk-host" "$app/Contents/MacOS/PuraDesk"
cp "$node_binary" "$app/Contents/Resources/node"
cp "$repo_dir/scripts/input-worker.mjs" "$repo_dir/scripts/adaptive-mirror.mjs" "$repo_dir/scripts/lan-probe.mjs" "$repo_dir/scripts/managed-mirror.mjs" "$repo_dir/scripts/virtual-display.mjs" "$app/Contents/Resources/"
printf '%s' "$provider" > "$app/Contents/Resources/display-provider.txt"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.xavier918.puradesk.mac</string>
  <key>CFBundleExecutable</key><string>PuraDesk</string>
  <key>CFBundleName</key><string>PuraDesk</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
codesign --force --timestamp=none --sign "$signing_identity" "$app/Contents/Resources/node"
codesign --force --timestamp=none --sign "$signing_identity" "$app"
codesign --verify --deep --strict "$app"
printf '%s\n' "$app"
