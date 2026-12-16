# EteSync (Etebase) server: end-to-end encrypted calendar/contacts/tasks
# sync, private (etesync.<privateDomain>). Clients: the phone app and the
# laptop's etesync-dav bridge (home/desktop/calendar.nix).
{ config, pkgs, ... }:
let
  priv = config.fox.server.privateDomain;

  # 0.15.1: nixpkgs' 0.14.2 breaks against the current Android app (HTTP 422).
  # Vendored - see etebase-server-0151.nix.
  etebase-server-0151 = pkgs.callPackage ../etebase-server-0151.nix { };
in
{
  services.etebase-server = {
    enable = true;
    package = etebase-server-0151;
    # The module offers no localhost bind, only 0.0.0.0 or a unix socket;
    # the firewall (base.nix) leaves just 22/80/443 open, so this is
    # unreachable off the box.
    port = 8001;
    settings = {
      allowed_hosts.allowed_host1 = "etesync.${priv}";
      # Django's SECRET_KEY. The server generates this file itself on first
      # run (secret.patch in the package); in the data dir so the backup
      # covers it. No sops secret needed for this service.
      global.secret_file = "/var/lib/etebase-server/secret";
    };
    # One user's encrypted blobs: SQLite. The module auto-migrates on
    # package change (this override counts).
  };

  fox.server.privateSites.etesync.upstream = "localhost:8001";

  # Snapshotted with sqlite3 .backup ahead of the nightly run (backup.nix),
  # and the live file excluded: a copied-live database can be torn.
  fox.server.backup.sqlite = [ "/var/lib/etebase-server/db.sqlite3" ];
  fox.server.backup.paths = [ "/var/lib/etebase-server" ];
  fox.server.backup.exclude = [ "/var/lib/etebase-server/db.sqlite3" ];
}
