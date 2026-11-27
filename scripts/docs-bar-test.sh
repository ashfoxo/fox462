#!/usr/bin/env bash
# Tests for docs-bar.sh: a new commit line alone isn't a change; copying
# clears a note; a changed body brings it back; a failed run says so.
# Run by `nix flake check` (flake.nix), or: bash scripts/docs-bar-test.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export DOCS_DIR=$t/state
mkdir -p "$DOCS_DIR/notes" "$t/bin"
printf '#!/bin/sh\ncat > "%s/clip"\n' "$t" > "$t/bin/wl-copy"
chmod +x "$t/bin/wl-copy"
export PATH=$t/bin:$PATH

bar() { bash "$here/docs-bar.sh" "$@"; }
fail() { echo "FAIL: $1" >&2; exit 1; }
note() { printf 'Generated from fox-den %s.\n\n%s\n' "$1" "$2" > "$DOCS_DIR/notes/a.md"; }

[ "$(bar list)" = "state none" ] || fail "no notes yet"

printf 'a\tfox-den · A\n' > "$DOCS_DIR/notes/titles.tsv"
note aaa "body one"
[ "$(bar list)" = "$(printf 'state changed\nnote a\tfox-den · A')" ] || fail "new note is changed"

bar copy a
grep -q "body one" "$t/clip" || fail "copied to clipboard"
[ "$(bar list)" = "state quiet" ] || fail "copied note is quiet"

note bbb "body one"
[ "$(bar list)" = "state quiet" ] || fail "commit line alone is not a change"

note ccc "body two"
[ "$(bar list | head -n1)" = "state changed" ] || fail "changed body"

bar copy ../a 2>/dev/null && fail "path outside notes accepted"

echo "failed docs failed, see journalctl -u fox-docs" > "$DOCS_DIR/result"
[ "$(bar list | head -n1)" = "state failed" ] || fail "failed run"
echo "docs-bar: ok"
