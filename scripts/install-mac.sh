#!/bin/zsh
# Builds the Mac app and installs it in /Applications.
set -euo pipefail
cd "${0:A:h}/.."
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
# Xcode's own build folder, or the one in DERIVED_DATA.
root="${DERIVED_DATA:-$(defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation 2>/dev/null || true)}"
[[ "$root" == /* ]] || root="$HOME/Library/Developer/Xcode/DerivedData"
derived="$root/Widget42-install"
built="$derived/Build/Products/Release/Widget42.app"
# The Dock and Finder show the file name, so it is the name of the app.
installed="/Applications/42 Widget.app"
old=/Applications/Widget42.app   # name used by earlier versions of this script
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

if pgrep -xq Widget42; then
    echo "Quit the 42 Widget app first (or press Stop in Xcode)." >&2
    exit 1
fi

# Clean: a reused build can get a new profile without being signed again, which breaks the signature.
xcodebuild -quiet -project Widget42.xcodeproj -scheme Widget42 -configuration Release \
    -destination "platform=macOS,arch=$(uname -m),name=My Mac" -derivedDataPath "$derived" \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration clean build
codesign --verify --deep --strict "$built"

if [[ -d "$old" ]]; then
    pluginkit -r "$old/Contents/PlugIns/PaceWidget.appex" || true
    "$lsregister" -u "$old" || true
    rm -rf "$old"
fi
rm -rf "$installed"
ditto "$built" "$installed"
# The system may pick the widget from a build copy instead of the installed one.
for copy in "$root"/Widget42-*/Build/Products/{Debug,Release}/Widget42.app(N); do
    pluginkit -r "$copy/Contents/PlugIns/PaceWidget.appex" || true
    "$lsregister" -u "$copy" || true
done
rm -rf "$built"
"$lsregister" -f -R "$installed"
pluginkit -a "$installed/Contents/PlugIns/PaceWidget.appex"

profile="$installed/Contents/embedded.provisionprofile"
echo "Installed. Signature valid until: $(security cms -D -i "$profile" 2>/dev/null | plutil -extract ExpirationDate raw -)"
