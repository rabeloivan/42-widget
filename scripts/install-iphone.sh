#!/bin/zsh
# Builds the iPhone app and installs it on a paired iPhone, keeping the app's data.
# Usage: scripts/install-iphone.sh [iPhone name or UDID, if more than one is paired]
set -euo pipefail
cd "${0:A:h}/.."
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
# Xcode's own build folder, or the one in DERIVED_DATA.
root="${DERIVED_DATA:-$(defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation 2>/dev/null || true)}"
[[ "$root" == /* ]] || root="$HOME/Library/Developer/Xcode/DerivedData"
derived="$root/Widget42-iphone"
built="$derived/Build/Products/Release-iphoneos/Widget42.app"
wanted="${1:-}"

json=$(mktemp)
trap 'rm -f "$json"' EXIT
xcrun devicectl list devices --quiet --json-output "$json" >/dev/null
phones=("${(@f)$(jq -r --arg wanted "$wanted" '
    .result.devices[]
    | select(.hardwareProperties.deviceType == "iPhone" and .hardwareProperties.reality == "physical"
             and .connectionProperties.pairingState == "paired")
    | select($wanted == "" or .deviceProperties.name == $wanted or .hardwareProperties.udid == $wanted)
    | "\(.hardwareProperties.udid)\t\(.deviceProperties.name)"' "$json")}")
phones=(${phones:#})

if (( $#phones == 0 )); then
    echo "No matching paired iPhone. Connect it, unlock it and trust this Mac." >&2
    exit 1
elif (( $#phones > 1 )); then
    echo "More than one iPhone is paired. Pass the name or UDID of one:" >&2
    print -l -- $phones >&2
    exit 1
fi
udid="${phones[1]%%$'\t'*}"
echo "Installing on ${phones[1]#*$'\t'}. Keep it unlocked."

xcodebuild -quiet -project Widget42.xcodeproj -scheme Widget42 -configuration Release \
    -destination "platform=iOS,id=$udid" -derivedDataPath "$derived" \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration build
codesign --verify --deep --strict "$built"
xcrun devicectl device install app --quiet --device "$udid" "$built"

profile="$built/embedded.mobileprovision"
echo "Installed. Signature valid until: $(security cms -D -i "$profile" 2>/dev/null | plutil -extract ExpirationDate raw -)"
