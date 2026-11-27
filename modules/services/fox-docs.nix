# Generated docs for the laptop: renders the fox-den notes (scripts/docs.nix
# collects, scripts/docs-render.py writes Markdown) from the last commit, as
# arlo (never root), into /var/lib/fox-docs/notes. Nothing leaves the machine:
# the bar shows "docs changed" when a note differs from what you last copied,
# and clicking one copies it to paste over its note by hand (scripts/docs-bar.sh,
# DocsMenu.qml). A desktop notification only when generating fails.
#
# Runs daily, 5 minutes after boot (a `nixos-rebuild boot` lands then), and on
# every commit or checkout (the path unit). Only committed work is documented.
#
# Try it now: sudo systemctl start fox-docs, then journalctl -u fox-docs
{ config, pkgs, lib, ... }:

let
  user = "arlo";
  repo = "/home/${user}/fox-den";
  dir = "/var/lib/fox-docs";
  python = pkgs.python3.withPackages (p: [ p.pyyaml ]);

  script = pkgs.writeShellApplication {
    name = "fox-docs";
    runtimeInputs = with pkgs; [ coreutils git config.nix.package libnotify ];
    text = ''
      dir=${dir}
      result() { printf '%s %s\n' "$1" "$2" > "$dir/result"; }
      set -E
      failed() {
        result failed "docs failed, see journalctl -u fox-docs"
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus" \
          notify-send -a "Docs" "Docs generation failed" "journalctl -u fox-docs" || true
      }
      trap failed ERR

      rev=$(git -C ${repo} rev-parse HEAD)
      flake="builtins.getFlake \"git+file://${repo}?rev=$rev\""
      # The renderer and collector come from the same commit as the data.
      src=$(nix eval --raw --expr "($flake).outPath")
      nix eval --json --expr "let f = $flake; in import (f.outPath + \"/scripts/docs.nix\") f" > "$dir/data.json"

      # Render aside and swap, so a failed run never leaves half the notes.
      rm -rf "$dir/notes.new" "$dir/notes.old"
      ${python}/bin/python3 -I "$src/scripts/docs-render.py" "$dir/data.json" "$src" "$dir/notes.new"
      [ -d "$dir/notes" ] && mv "$dir/notes" "$dir/notes.old"
      mv "$dir/notes.new" "$dir/notes"
      rm -rf "$dir/notes.old"

      touch "$dir/last-success"
      result ok "from ''${rev:0:7}"
    '';
  };
in
{
  systemd.services.fox-docs = {
    description = "Generate the fox-den notes";
    environment.HOME = "/home/${user}";
    serviceConfig = {
      Type = "oneshot";
      User = user;
      ExecStart = lib.getExe script;
      StateDirectory = "fox-docs";
      StateDirectoryMode = "0755";
    };
  };

  systemd.timers.fox-docs = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      OnBootSec = "5min";
      Persistent = true;
      RandomizedDelaySec = "10min";
    };
  };

  # Git appends to logs/HEAD on every commit and checkout.
  # shortcut: a commit made while a run is going is picked up at the next
  # trigger, not straight away; fine at daily granularity.
  systemd.paths.fox-docs = {
    wantedBy = [ "paths.target" ];
    pathConfig.PathChanged = "${repo}/.git/logs/HEAD";
  };
}
