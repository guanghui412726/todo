#!/bin/bash
set -euo pipefail

fail() { echo "FAIL: $*" >&2; exit 1; }
[[ $# == 2 ]] || fail "usage: $0 <Todo.app> <Todo.dmg>"
app=$1
dmg=$2
[[ -d "$app" ]] || fail "missing Todo.app: $app"
[[ -f "$dmg" ]] || fail "missing Todo.dmg: $dmg"

plist="$app/Contents/Info.plist"
check_key() {
    local key=$1 type=$2 expected=$3 actual
    actual=$(plutil -extract "$key" raw -expect "$type" "$plist") &&
        [[ "$actual" == "$expected" ]] || fail "$key must be $expected in $plist"
}
check_key CFBundleIdentifier string com.local.todo
check_key CFBundleName string Todo
check_key CFBundleDisplayName string Todo
check_key LSUIElement bool true
check_key CFBundleExecutable string Todo
check_key CFBundlePackageType string APPL
check_key LSMinimumSystemVersion string 14.0
check_key CFBundleIconFile string AppIcon.icns

check_sandbox() {
    local target=$1 description=$2 arch enabled
    for arch in arm64 x86_64; do
        enabled=$(codesign --display --xml --architecture "$arch" --entitlements - "$target" 2>/dev/null |
            plutil -extract 'com\.apple\.security\.app-sandbox' raw -expect bool -o - - 2>/dev/null) &&
            [[ "$enabled" == true ]] || fail "app sandbox must be enabled in $description ($arch)"
    done
    echo "$description has App Sandbox enabled for arm64 and x86_64"
}

binary="$app/Contents/MacOS/Todo"
[[ -f "$binary" && -x "$binary" ]] || fail "missing executable: $binary"
[[ -s "$app/Contents/Resources/AppIcon.icns" ]] || fail "missing AppIcon.icns"
lipo "$binary" -verify_arch arm64 x86_64 || fail "Todo must contain arm64 and x86_64"
echo "Todo architectures: $(lipo -archs "$binary")"
codesign --verify --deep --strict --verbose=2 "$app" || fail "invalid app signature"
for arch in arm64 x86_64; do
    signature=$(codesign --display --architecture "$arch" --verbose=4 "$app" 2>&1) &&
        grep -qx 'Signature=adhoc' <<< "$signature" || fail "expected an ad-hoc signature for $arch"
    echo "$arch Signature=adhoc"
done
check_sandbox "$app" "source app"

mountpoint=$(mktemp -d "${TMPDIR:-/tmp}/todo-verify.XXXXXXXX")
attached=false
cleanup() {
    if [[ "$attached" == true ]]; then
        hdiutil detach "$mountpoint" || { echo "Detach manually: $mountpoint" >&2; return 1; }
    fi
    rmdir "$mountpoint"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
hdiutil attach -readonly -nobrowse -mountpoint "$mountpoint" "$dmg" || fail "cannot attach Todo.dmg: $dmg"
attached=true
mounted_app="$mountpoint/Todo.app"
mounted_binary="$mounted_app/Contents/MacOS/Todo"
[[ -d "$mounted_app" && ! -L "$mounted_app" ]] || fail "Todo.app in disk image must be a directory, not a symlink"
[[ -f "$mounted_binary" && -x "$mounted_binary" ]] || fail "missing executable in disk image: $mounted_binary"
[[ -L "$mountpoint/Applications" && "$(readlink "$mountpoint/Applications")" == /Applications ]] ||
    fail "missing Applications link to /Applications in disk image"
codesign --verify --deep --strict --verbose=2 "$mounted_app" || fail "invalid app signature in disk image"
check_sandbox "$mounted_app" "mounted app"
diff -qr "$app/Contents" "$mounted_app/Contents" || fail "mounted app differs from $app"
hdiutil detach "$mountpoint" || fail "cannot detach Todo.dmg"
attached=false
echo "PASS: validated $app and $dmg"
