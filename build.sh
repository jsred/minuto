#!/bin/zsh
set -eu
cd "${0:A:h}"
sdk=$(./sparkle.sh)
app="build/Minuto.app"
plutil -lint Info.plist Resources/*.lproj/*.strings
rm -rf "$app"
mkdir -p "$app/Contents/Frameworks"
ditto "$sdk/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
# macOS usa representaciones distintas para pantallas estándar y Retina.
icons="build/Minuto.iconset"
mkdir -p "$icons"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Assets/Minuto.png --out "$icons/icon_${size}x${size}.png" >/dev/null
    sips -z "$((size * 2))" "$((size * 2))" Assets/Minuto.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil --convert icns "$icons" --output "$app/Contents/Resources/Minuto.icns"

cp -R Resources/*.lproj "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/"
cp "$sdk/LICENSE" "$app/Contents/Resources/Sparkle-LICENSE.txt"
swiftc -parse-as-library -swift-version 5 -O -target arm64-apple-macos14.0 *.swift -F "$sdk" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks -o "$app/Contents/MacOS/Minuto"
codesign -fs - --identifier local.julian.minuto "$app"
codesign --verify --deep --strict "$app"
