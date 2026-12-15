#!/bin/bash
set -euo pipefail
src="$(cd "$(dirname "$0")/.." && pwd)"
output="${1:-$src/build}"
mkdir -p "$output"
output="$(cd "$output" && pwd)"
build="$output/Intermediate"
settings_folder="kr.baram.air"
tools="$(dirname "$(dirname "$(dirname "$(xcrun --find swiftc)")")")"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
app="$output/Baram.app"
widget="$app/Contents/PlugIns/BaramWidget.appex"
mkdir -p "$app/Contents/"{MacOS,Resources} "$widget/Contents/"{MacOS,Resources} "$build"
python3 - "$tools/usr/share/swift/SwiftConstantValues/AppIntents.json" "$build/protocols.json" <<'PYTHON'
import json
from pathlib import Path
import sys

source, output = map(Path, sys.argv[1:])
protocols = json.loads(source.read_text())
if isinstance(protocols, dict):
    protocols = protocols["constValueProtocols"]
output.write_text(json.dumps(protocols))
PYTHON
cp "$src/App/AppIcon.icns" "$src/App/Resources/Stations.json" "$app/Contents/Resources/"
xcode_version="$(xcodebuild -version | awk '/Build version/{print $3}')"
for module in Baram BaramWidget; do
    if [[ "$module" == Baram ]]; then
        bundle="$app"
        category=App
        product=APPL
        identifier=kr.baram.air
    else
        bundle="$widget"
        category=Widget
        product=XPC!
        identifier=kr.baram.air.widget
    fi
    files=("$src/$category/"*.swift "$src/Shared/"*.swift)
    entry_flags=()
    if [[ "$category" == Widget ]]; then
        entry_flags=(-Xlinker -e -Xlinker _NSExtensionMain -Xlinker -u -Xlinker _main)
    fi
    printf '%s\n' "${files[@]}" > "$build/$module.sources"
    for arch in arm64 x86_64; do
        xcrun swiftc -target "$arch-apple-macosx14.0" -sdk "$sdk" -O -whole-module-optimization \
          -module-name "$module" -Xfrontend -const-gather-protocols-file -Xfrontend "$build/protocols.json" \
          -emit-const-values-path "$build/$module.$arch.const.json" "${files[@]}" ${entry_flags[@]+"${entry_flags[@]}"} -o "$build/$module.$arch"
    done
    printf '%s\n' "$build/$module.arm64.const.json" > "$build/$module.constlist"
    xcrun lipo -create "$build/$module.arm64" "$build/$module.x86_64" -output "$bundle/Contents/MacOS/$module"
    xcrun appintentsmetadataprocessor --output "$bundle/Contents/Resources" --toolchain-dir "$tools" \
      --module-name "$module" --sdk-root "$sdk" --xcode-version "$xcode_version" --platform-family macOS \
      --deployment-target 14.0 --target-triple arm64-apple-macos14.0 \
      --source-file-list "$build/$module.sources" --swift-const-vals-list "$build/$module.constlist"
    python3 - "$src/Config/$category-Info.plist" "$bundle/Contents/Info.plist" "$identifier" "$product" "$module" "$settings_folder" <<'PY'
import plistlib
import sys
source, output, identifier, package_type, executable, settings_folder = sys.argv[1:]
with open(source, 'rb') as stream:
    info = plistlib.load(stream)
info.update(CFBundleIdentifier=identifier, CFBundlePackageType=package_type,
            CFBundleExecutable=executable, CFBundleVersion='4', CFBundleInfoDictionaryVersion='6.0',
            CFBundleShortVersionString='0.2.0', LSMinimumSystemVersion='14.0',
            CFBundleSupportedPlatforms=['MacOSX'], DTPlatformName='macosx',
            BaramLocalSettingsFolder=settings_folder)
info.setdefault('CFBundleName', info['CFBundleDisplayName'])
with open(output, 'wb') as stream:
    plistlib.dump(info, stream)
PY
done
# Ad-hoc signatures cannot share a protected App Group on macOS 15 and newer.
# Give the local-build widget read-only access to this app's settings directory.
python3 - "$src/Config" "$build" "$settings_folder" <<'PY'
from pathlib import Path
import plistlib
import sys

config, intermediates = map(Path, sys.argv[1:3])
folder = sys.argv[3]
for name, access in (("App", "read-write"), ("Network", "read-only")):
    entitlements = plistlib.loads((config / f"{name}.entitlements").read_bytes())
    entitlements.pop("com.apple.security.application-groups", None)
    entitlements[f"com.apple.security.temporary-exception.files.home-relative-path.{access}"] = [
        f"/Library/Application Support/{folder}/"
    ]
    (intermediates / f"{name}.entitlements").write_bytes(plistlib.dumps(entitlements))
PY
codesign -f -s - --entitlements "$build/Network.entitlements" "$widget"
codesign -f -s - --entitlements "$build/App.entitlements" "$app"
codesign --verify --deep --strict --verbose=2 "$app"
