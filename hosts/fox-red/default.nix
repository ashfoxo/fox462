# fox-red: the Hetzner VPS. It uses the shared server modules, has its own
# sops keys (.sops.yaml here), and is deployed from the laptop with
# ./deploy.sh fox-red. What it runs is the list of services below.
#
# All timers are UTC (local is EST/EDT: subtract 5 or 4). The nightly order
# is in README.md, "Nightly schedule".
{ ... }:
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/server

    ../../modules/server/services/blog.nix
    ../../modules/server/services/forgejo.nix
    ../../modules/server/services/gatus.nix
    ../../modules/server/services/jellyfin.nix
    ../../modules/server/services/matrix.nix
    ../../modules/server/services/youtube.nix
    ../../modules/server/services/miniflux.nix
    ../../modules/server/services/mollysocket.nix
    ../../modules/server/services/music.nix
    ../../modules/server/services/ntfy.nix
    ../../modules/server/services/spoken.nix
    ../../modules/server/services/syncthing.nix
    ../../modules/server/services/torrent.nix
    ../../modules/server/services/arr.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";

  # The values that make this server this server. Everything else comes from
  # modules/server and the services imported above.
  fox.server = {
    domain = "arlofox.net";               # blog, Git
    privateDomain = "emberfox.net";       # NetBird-only sites
    backup.repository = "s3:https://s3.fr-par.scw.cloud/bagger-red";
    # The Address line of the Mullvad config for mullvad-torrent-key (its own
    # Mullvad device). The server is picked among Germany's and changes every
    # 6 hours on the hour, or when it stops answering.
    torrent.mullvad = {
      addresses = [ "10.71.222.141/32" "fc00:bbbb:bbbb:bb01::8:de8c/128" ];
      rotateEveryHours = 6;
    };
  };

  boot.loader.grub = {
    enable = true;
    device = "/dev/sda";
    # Rollback targets from the rescue console. GC (common/nix.nix) keeps
    # 30 days of generations; this caps how many reach the boot menu.
    configurationLimit = 20;
  };

  networking.hostName = "fox-red";

  # Compressed swap in RAM: a spike gets room to breathe instead of the
  # kernel killing whichever service it picks. The VPS has no other swap.
  zramSwap.enable = true;

  # Ignore routes and exit nodes pushed from the NetBird dashboard, as the
  # laptop and fox-green do: otherwise whoever controls the account could
  # steer this box's outbound traffic (bridges, restic) through their peer.
  # Its Njalla token is tied to its own IP, so it needs no route.
  services.netbird.clients.netbird.config.DisableClientRoutes = true;

  # This server's own Bitwarden key, "fox-red - main" (the rest: server/base.nix).
  users.users.arlo.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOTGiuFvi1cEpBHjp5KXTf4r5ElMoo+YTgqbQx82r2CB"
  ];

  ############################################################################
  # Upgrades
  ############################################################################

  # The release line is pinned in flake.nix now, not by a channel URL here.
  #
  # system.autoUpgrade is deliberately OFF for the rebuild. The old one
  # rebuilt from /etc/nixos/configuration.nix every night at 03:00, which
  # would quietly undo whatever was deployed from this flake that day. Every
  # deploy comes from the workstation instead (deploy.sh). deploy.sh does NOT
  # update flake.lock: run `nix flake update` (or let the laptop's update
  # check do it) before deploying, so security fixes keep landing.
  #
  # A pinned release goes EOL quietly. The laptop's update check
  # (modules/services/auto-update.nix) says when a newer one is out; 26.11
  # needs to move to 27.05 by the end of June 2027.

  # NOT the NixOS release. This is the install-time compatibility marker, and
  # it is what pins PostgreSQL's major version under Miniflux. Leave at 24.11.
  system.stateVersion = "24.11";
}
