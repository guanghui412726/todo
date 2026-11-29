#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

configuration=${1:-Release}
case "$configuration" in
    Debug|Release) ;;
    *) echo "Usage: $0 [Debug|Release]" >&2; exit 2 ;;
esac

mkdir -p build dist
# Serialize use of the derived data, generated iconset and release paths.
lock=build/.todo-packaging-lock
mkdir "$lock" || { echo "Packaging lock exists at $PWD/$lock" >&2; exit 1; }
work=
publishing=false
cleanup() {
    local status=$?
    if [[ "$publishing" == true ]]; then
        # Move only outputs installed by this run, then restore the previous pair.
        for name in Todo.app Todo.dmg; do
            if [[ ! -e "$work/new/$name" && ! -L "$work/new/$name" ]]; then
                mv "dist/$name" "$work/new/$name" || { echo "Recover outputs from $work" >&2; exit 1; }
            fi
            if [[ -e "$work/old/$name" || -L "$work/old/$name" ]]; then
                mv "$work/old/$name" "dist/$name" || { echo "Recover outputs from $work" >&2; exit 1; }
            fi
        done
    fi
    if [[ -n "$work" ]]; then rm -rf -- "$work"; fi
    rmdir "$lock"
    exit "$status"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
work=$(mktemp -d "$PWD/dist/.todo-package.XXXXXXXX")
mkdir "$work/new" "$work/old" "$work/staging"

xcrun xcodebuild -scheme Todo -configuration "$configuration" -destination 'generic/platform=macOS' \
    -derivedDataPath build ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO build

xcrun swiftc -module-cache-path "$PWD/build/ModuleCache.noindex" \
    Scripts/generate-icons.swift Sources/Todo/UI/TaskBeanIconRenderer.swift -o "$work/generate-icons"
"$work/generate-icons" Resources/AppIcon.iconset

app="$work/new/Todo.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "build/Build/Products/$configuration/Todo" "$app/Contents/MacOS/Todo"
cp Resources/Info.plist "$app/Contents/Info.plist"
iconutil -c icns Resources/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
codesign --force --deep --sign - --entitlements Resources/Todo.entitlements "$app"

ditto "$app" "$work/staging/Todo.app"
ln -s /Applications "$work/staging/Applications"
hdiutil create -volname Todo -srcfolder "$work/staging" -format UDZO "$work/new/Todo.dmg"

publishing=true
for name in Todo.app Todo.dmg; do
    if [[ -e "dist/$name" || -L "dist/$name" ]]; then mv "dist/$name" "$work/old/$name"; fi
    mv "$work/new/$name" "dist/$name"
done
publishing=false
echo "Created dist/Todo.app and dist/Todo.dmg"
