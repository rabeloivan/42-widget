# Sourced by the other scripts: selects the full Xcode and sets `root`, the folder for build output.
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
# Xcode's own build folder, or the one in DERIVED_DATA.
root="${DERIVED_DATA:-$(defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation 2>/dev/null || true)}"
[[ "$root" == /* ]] || root="$HOME/Library/Developer/Xcode/DerivedData"
