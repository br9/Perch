#!/bin/zsh
# Builds and signs Perch.app into ./build.
#
#   Scripts/build.sh           build only
#   Scripts/build.sh install   also copy to /Applications and relaunch
set -euo pipefail
cd "${0:A:h}/.."

swift build -c release
bin=$(swift build -c release --show-bin-path)
app=build/Perch.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/Perch" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/AppIcon.icns Resources/en.lproj Resources/tr.lproj "$app/Contents/Resources/"

# A stable identity keeps macOS from asking for permissions again after each
# build. Without one the app is signed ad hoc.
identity=$(security find-identity -v -p codesigning | awk 'NR==1 && $2 ~ /^[0-9A-F]+$/ {print $2}')
sign() { codesign --force --options runtime --timestamp=none --sign "${identity:--}" "$@" }

for service in Ruler Media; do
  xpc="$app/Contents/XPCServices/local.perch.${service:l}.xpc"
  mkdir -p "$xpc/Contents/MacOS" "$xpc/Contents/Resources"
  cp "$bin/Perch$service" "$xpc/Contents/MacOS/"
  cp "Resources/$service-Info.plist" "$xpc/Contents/Info.plist"
  if [[ $service == Media ]]; then
    library="$xpc/Contents/Resources/libPerchMedia.dylib"
    clang -O2 -fobjc-arc -fvisibility=hidden -dynamiclib -arch arm64 -arch arm64e \
      -mmacosx-version-min=14.0 -framework AppKit -o "$library" Bridge/media.m
    sign "$library"
  fi
  sign "$xpc"
done
sign --entitlements Resources/Perch.entitlements "$app"
codesign --verify --strict --deep "$app"
echo "Built $app"

if [[ "${1:-}" == install ]]; then
  if pgrep -x Perch >/dev/null; then
    osascript -e 'tell application id "local.perch" to quit'
    while pgrep -x Perch >/dev/null; do sleep 0.2; done
  fi
  rm -rf /Applications/Perch.app
  cp -R "$app" /Applications/
  open /Applications/Perch.app
  echo "Installed /Applications/Perch.app"
fi
