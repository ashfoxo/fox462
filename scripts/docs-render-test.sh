#!/usr/bin/env bash
# Tests for docs-render.py: same input, same bytes; a local-only vhost is never
# listed as public; NixOS's empty OnCalendar reset entry doesn't show.
# Run by `nix flake check` (flake.nix), or: bash scripts/docs-render-test.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT

mkdir -p "$t/repo/hosts/h"
printf 'creation_rules:\n  - path_regex: ^secrets/\n    key_groups:\n      - age: [age1hostkey]\n' > "$t/repo/hosts/h/.sops.yaml"
cat > "$t/data.json" <<'EOF'
{"commit": "abc1234", "watch": {"h": {"watchedBy": "g", "heartbeats": {"health": "15m"},
  "endpoints": [{"name": "blog", "url": "https://example.org"}]}},
 "hosts": {"h": {"hostName": "h", "users": {"arlo": ["wheel"]}, "mutableUsers": false,
  "fileSystems": {"/": {"fsType": "ext4", "device": "/dev/sda1", "options": []}}, "persistence": {},
  "hardening": {"usbguard": false, "lockKernelModules": false, "protectKernelImage": false, "sshServer": true, "secureBoot": false, "fail2ban": true},
  "firewall": {"tcp": [443, 22], "udp": [], "interfaces": {}}, "netbird": ["wt0"], "mullvadApp": false,
  "exitNode": null, "torrentTunnel": null,
  "sites": {"privateDomain": "p.example", "public": true, "private": {"rss": "127.0.0.1:8080"},
            "publicHosts": ["example.org", "http://127.0.0.1:8099"]},
  "containers": {}, "backups": {},
  "secrets": {"njalla-token": "hosts/h/secrets/njalla-token"},
  "timers": {"fstrim": {"timer": {"OnCalendar": ["", "weekly"]}, "description": ""}}, "userTimers": {},
  "alertOnFailure": {"drop-sort": {"title": "drop sort FAILED", "priority": "high"}}}}}
EOF

python3 -I "$here/docs-render.py" "$t/data.json" "$t/repo" "$t/a"
python3 -I "$here/docs-render.py" "$t/data.json" "$t/repo" "$t/b"
diff -r "$t/a" "$t/b"

fail() { echo "FAIL: $1" >&2; exit 1; }
head -n1 "$t/a/index.md" | grep -q '^Generated from fox-den abc1234\.' || fail "commit line"
grep -q '127.0.0.1:8099' "$t/a/services.md" && fail "local vhost listed as public"
grep -q '| `fstrim` | weekly |' "$t/a/schedules-monitoring.md" || fail "empty OnCalendar entry"
grep -q 'h host key' "$t/a/backups-secrets.md" || fail "host key label"
[ "$(wc -l < "$t/a/titles.tsv")" = 5 ] || fail "titles.tsv"
echo "docs-render: ok"
