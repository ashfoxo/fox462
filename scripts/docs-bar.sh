#!/usr/bin/env bash
# The bar's side of the generated notes (modules/services/fox-docs.nix).
#
#   docs-bar.sh list         state, then one "note <file>\t<title>" per changed note
#   docs-bar.sh copy <file>  put the note on the clipboard and mark it copied
#
# A note counts as changed when everything below its first line (the commit
# line) differs from what was last copied, so a commit that changes nothing
# documented changes nothing here. State: failed | changed | quiet | none.
# DOCS_DIR overrides /var/lib/fox-docs (for the test).
set -euo pipefail

dir=${DOCS_DIR:-/var/lib/fox-docs}

body_hash() { tail -n +2 "$1" | sha256sum | cut -d' ' -f1; }

case "${1:-}" in
  list)
    res=$(cat "$dir/result" 2>/dev/null || true)
    if [ "${res%% *}" = failed ]; then echo "state failed"; echo "error ${res#* }"; exit 0; fi
    [ -f "$dir/notes/titles.tsv" ] || { echo "state none"; exit 0; }
    changed=()
    while IFS=$'\t' read -r file title; do
      [ "$(body_hash "$dir/notes/$file.md")" = "$(cat "$dir/copied/$file.sha256" 2>/dev/null || true)" ] \
        || changed+=("note $file	$title")
    done < "$dir/notes/titles.tsv"
    if [ ${#changed[@]} -eq 0 ]; then echo "state quiet"; else echo "state changed"; printf '%s\n' "${changed[@]}"; fi
    ;;
  copy)
    file=${2:?usage: docs-bar.sh copy <file>}
    # Only names from titles.tsv, so a bad argument can't point outside notes/.
    cut -f1 "$dir/notes/titles.tsv" | grep -qxF -- "$file" || { echo "docs-bar: no note $file" >&2; exit 1; }
    note="$dir/notes/$file.md"
    hash=$(body_hash "$note")   # before copying, so a regenerate mid-click can't mark unseen text as copied
    wl-copy < "$note"
    mkdir -p "$dir/copied"
    printf '%s\n' "$hash" > "$dir/copied/$file.sha256"
    ;;
  *) echo "usage: docs-bar.sh list | copy <file>" >&2; exit 2 ;;
esac
