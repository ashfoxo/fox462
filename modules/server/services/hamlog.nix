# hamlog-fetch: mirror the X6100's ADIF logs onto this server over Tailscale,
# so the log survives with no laptop involved. The nightly restic backs the
# mirror up (backup.paths below); the laptop's hamlog command will later pull
# it over NetBird to build the local page.
{ pkgs, ... }:
{
  # This server joins the tailnet only to reach the radio. accept-dns stays
  # off (DNS belongs to NetBird here), so MagicDNS names do not resolve:
  # the script uses the radio's Tailscale address, which is stable.
  # Login once on the console: sudo tailscale up
  # --accept-dns=false --netfilter-mode=off
  services.tailscale = {
    enable = true;
    openFirewall = true; # UDP 41641: direct path instead of DERP relay
  };

  systemd.services.hamlog-fetch = {
    description = "Mirror the X6100's ADIF logs over Tailscale";
    after = [ "tailscaled.service" ];
    wants = [ "tailscaled.service" ];
    serviceConfig = {
      Type = "oneshot";
      # hamlog-fetch holds the ssh key (never backed up); hamlog the mirror.
      StateDirectory = "hamlog hamlog-fetch";
    };
    # Deliberately no alerting: while the radio is off, this fails on every
    # run, so failure alerts would be noise. Failures are in the journal, and
    # the source of truth stays on the radio's card.
    script = ''
      set -euo pipefail
      key=/var/lib/hamlog-fetch/id_ed25519
      # Generated on first run; its .pub goes on the radio, System > SSH.
      [ -f "$key" ] || ${pkgs.openssh}/bin/ssh-keygen -t ed25519 -N "" -C fox-red-hamlog -f "$key"
      # shortcut: TOFU host keys (accept-new); the name resolves only inside
      # the tailnet, upgrade when the radio can pre-pin its host key.
      SSH="${pkgs.openssh}/bin/ssh -i $key -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/var/lib/hamlog-fetch/known_hosts"
      # Plain ssh only: the radio needs nothing beyond find and cat.
      # Fresh mirror each run: a QSO deleted on the radio's Logs page must
      # vanish here too, and the whole set is a few hundred KB.
      new=/var/lib/hamlog/mnt.new
      ${pkgs.coreutils}/bin/rm -rf "$new"
      # The loop below only creates $new if there are files: an empty radio
      # (no QSOs yet, or the radio wiped) must still be a success.
      ${pkgs.coreutils}/bin/mkdir -p "$new"
      $SSH root@100.72.223.61 'find /mnt -type f -name "*.adi"' > "$new.list"
      while IFS= read -r f; do
        [ -n "$f" ] || continue
        ${pkgs.coreutils}/bin/mkdir -p "$new/$(dirname "$f")"
        $SSH root@100.72.223.61 "cat '$f'" > "$new/$f.tmp"
        ${pkgs.coreutils}/bin/mv "$new/$f.tmp" "$new/$f"
      done < "$new.list"
      ${pkgs.coreutils}/bin/rm -f "$new.list"
      ${pkgs.coreutils}/bin/rm -rf /var/lib/hamlog/mnt
      ${pkgs.coreutils}/bin/mv "$new" /var/lib/hamlog/mnt
    '';
  };

  systemd.timers.hamlog-fetch = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 00,06,12,18:00:00"; # UTC, like every timer here
      Persistent = true;
    };
  };

  # The mirrored logs ride the nightly backup.
  fox.server.backup.paths = [ "/var/lib/hamlog" ];
}