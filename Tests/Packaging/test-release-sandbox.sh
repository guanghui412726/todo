#!/bin/bash
# Exercise the release validator against signed apps with and without the sandbox.
set -euo pipefail
cd "$(dirname "$0")/../.."

fixture=$(mktemp -d "${TMPDIR:-/tmp}/todo-sandbox.XXXXXXXX")
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/unsandboxed" "$fixture/sandboxed"
ditto "${1:-dist/Todo.app}" "$fixture/unsandboxed/Todo.app"
codesign --force --sign - "$fixture/unsandboxed/Todo.app"
ditto "$fixture/unsandboxed/Todo.app" "$fixture/sandboxed/Todo.app"
cat > "$fixture/sandbox.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <true/>
</dict>
</plist>
PLIST
codesign --force --sign - --entitlements "$fixture/sandbox.plist" "$fixture/sandboxed/Todo.app"

for variant in unsandboxed sandboxed; do
    ln -s /Applications "$fixture/$variant/Applications"
    hdiutil create -volname Todo -srcfolder "$fixture/$variant" -format UDZO "$fixture/$variant.dmg"
done

expect_rejection() {
    local expected=$1 app=$2 dmg=$3 output
    if output=$(bash Scripts/check-release.sh "$app" "$dmg" 2>&1); then
        echo "Validator accepted a release with an unsandboxed app" >&2
        return 1
    fi
    if [[ "$output" != *"$expected"* ]]; then
        printf 'Expected %s, got:\n%s\n' "$expected" "$output" >&2
        return 1
    fi
}

expect_rejection "app sandbox must be enabled in source app" \
    "$fixture/unsandboxed/Todo.app" "$fixture/unsandboxed.dmg"
expect_rejection "app sandbox must be enabled in mounted app" \
    "$fixture/sandboxed/Todo.app" "$fixture/unsandboxed.dmg"
bash Scripts/check-release.sh "$fixture/sandboxed/Todo.app" "$fixture/sandboxed.dmg"
echo "PASS: rejected missing sandbox in source and mounted apps"
