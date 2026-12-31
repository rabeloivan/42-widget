#!/bin/zsh
# Checks everything without signing or installing: script syntax, Swift format, package tests, and both builds.
set -euo pipefail
cd "${0:A:h}/.."
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
# Xcode's own build folder, or the one in DERIVED_DATA.
root="${DERIVED_DATA:-$(defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation 2>/dev/null || true)}"
[[ "$root" == /* ]] || root="$HOME/Library/Developer/Xcode/DerivedData"
derived="$root/Widget42-check"
# Always deleted: the system may run the widget from a build copy instead of the installed one.
trap 'rm -rf "$derived"' EXIT

for script in scripts/*.sh; do
    zsh -n "$script"
done
echo "Scripts: ok"

swift format lint --strict --recursive App Widget Shared PaceCore/Package.swift PaceCore/Sources PaceCore/Tests scripts
echo "Format: ok"

swift test --quiet --package-path PaceCore
echo "Tests: ok"

for platform in macOS iOS; do
    xcodebuild -quiet -project Widget42.xcodeproj -scheme Widget42 \
        -destination "generic/platform=$platform" -derivedDataPath "$derived" \
        CODE_SIGNING_ALLOWED=NO build
    echo "Build for $platform: ok"
done
