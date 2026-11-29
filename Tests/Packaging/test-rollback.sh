#!/bin/bash
# Exercise the actual packaging and publication sequence in an isolated checkout.
set -euo pipefail
cd "$(dirname "$0")/../.."
fixture=$(mktemp -d "${TMPDIR:-/tmp}/todo-rollback.XXXXXXXX")
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/repo/dist" "$fixture/bin"
cp -R Package.swift Sources Tests Resources Scripts "$fixture/repo/"
cd "$fixture/repo"
ln -s previous-missing-app dist/Todo.app
ln -s previous-missing-image dist/Todo.dmg

# Interrupt the publisher once the first new output and both backups exist.
cat > "$fixture/bin/mv" <<'SH'
#!/bin/bash
if [[ "$1" == */new/Todo.dmg && "$2" == dist/Todo.dmg ]]; then
    touch "$ROLLBACK_PROBE"
    kill -TERM "$PPID"
    exit 1
fi
exec /bin/mv "$@"
SH
chmod +x "$fixture/bin/mv"
export ROLLBACK_PROBE="$fixture/injected"
if PATH="$fixture/bin:$PATH" bash Scripts/build-dmg.sh Release; then
    echo "Expected publication to fail" >&2
    exit 1
fi
[[ -f "$ROLLBACK_PROBE" ]] || { echo "Packaging failed before publication" >&2; exit 1; }
for entry in Todo.app Todo.dmg; do
    case "$entry" in
        Todo.app) target=previous-missing-app ;;
        Todo.dmg) target=previous-missing-image ;;
    esac
    [[ -L "dist/$entry" && "$(readlink "dist/$entry")" == "$target" ]] ||
        { echo "Rollback did not restore dist/$entry -> $target" >&2; exit 1; }
done
[[ ! -d build/.todo-packaging-lock ]]
echo "PASS: restored both dangling links after publication failed"
