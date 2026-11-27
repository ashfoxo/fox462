# What the generated fox-den notes show, collected from the evaluated
# configurations. Takes the flake at one commit; scripts/docs-render.py turns
# the JSON into Markdown. Run by modules/services/fox-docs.nix.
#
#   nix eval --json --expr 'let f = builtins.getFlake "git+file:///home/arlo/fox-den?rev=<rev>"; in import "${f}/scripts/docs.nix" f'
flake:
let
  lib = flake.inputs.nixpkgs.lib;
  src = "${flake}/";
  rel = p: lib.removePrefix src (toString p);

  # Only the fields the notes use, so nothing un-serialisable slips in.
  timerOf = t: lib.filterAttrs (n: _: lib.elem n [ "OnCalendar" "OnBootSec" "OnUnitActiveSec" "OnStartupSec" "RandomizedDelaySec" "Persistent" ]) t;

  host = name: nixos:
    let
      c = nixos.config;
      srv = c.fox.server or null;
      fw = c.networking.firewall;
      persist = c.environment.persistence or { };
      hm = c.home-manager.users or { };
    in
    {
      hostName = c.networking.hostName;
      users = lib.mapAttrs (_: u: u.extraGroups) (lib.filterAttrs (_: u: u.isNormalUser) c.users.users);
      mutableUsers = c.users.mutableUsers;
      fileSystems = lib.mapAttrs (_: f: { inherit (f) fsType device options; }) c.fileSystems;
      persistence = lib.mapAttrs
        (_: p: {
          directories = map (d: d.directory) p.directories;
          files = map (f: f.file) p.files;
          users = lib.mapAttrs (_: u: map (d: d.directory) u.directories ++ map (f: f.file) u.files) p.users;
        })
        persist;
      hardening = {
        usbguard = c.services.usbguard.enable;
        lockKernelModules = c.security.lockKernelModules;
        protectKernelImage = c.security.protectKernelImage;
        sshServer = c.services.openssh.enable;
        secureBoot = c.boot.lanzaboote.enable or false;
        fail2ban = c.services.fail2ban.enable;
      };
      firewall = {
        tcp = fw.allowedTCPPorts;
        udp = fw.allowedUDPPorts;
        interfaces = lib.filterAttrs (_: i: i.tcp != [ ] || i.udp != [ ])
          (lib.mapAttrs (_: i: { tcp = i.allowedTCPPorts; udp = i.allowedUDPPorts; }) fw.interfaces);
      };
      netbird = lib.mapAttrsToList (_: cl: cl.interface) c.services.netbird.clients;
      mullvadApp = c.services.mullvad-vpn.enable;
      exitNode = if srv ? exitNodes then { inherit (srv.exitNodes.mullvad) country city rotateEveryHours; } else null;
      torrentTunnel = if srv ? torrent then { inherit (srv.torrent.mullvad) rotateEveryHours; } else null;

      sites =
        if srv == null || !srv.caddy.enable then null else {
          privateDomain = srv.privateDomain;
          public = srv.caddy.public;
          private = lib.mapAttrs (_: s: s.upstream) srv.privateSites;
          publicHosts = lib.filter (n: !lib.hasPrefix "*." n) (lib.attrNames c.services.caddy.virtualHosts);
        };
      containers = lib.mapAttrs (_: k: k.image) c.virtualisation.oci-containers.containers;

      backups = lib.mapAttrs
        (_: b: { inherit (b) repository paths exclude pruneOpts; timer = timerOf b.timerConfig; })
        c.services.restic.backups;
      secrets = lib.mapAttrs (_: s: rel s.sopsFile) (c.sops.secrets or { });

      timers = lib.mapAttrs
        (n: t: { timer = timerOf t.timerConfig; description = c.systemd.services.${n}.description or ""; })
        (lib.filterAttrs (_: t: t.enable) c.systemd.timers);
      userTimers = lib.concatMapAttrs
        (_: u: lib.mapAttrs
          (n: t: { timer = timerOf (t.Timer or { }); description = u.systemd.user.services.${n}.Unit.Description or ""; })
          u.systemd.user.timers)
        hm;

      alertOnFailure = if srv == null then { } else srv.monitoring.alertOnFailure;
    };
in
{
  commit = flake.shortRev or flake.dirtyShortRev or "unknown";
  hosts = lib.mapAttrs host flake.nixosConfigurations;
  watch = import "${flake}/modules/server/watch.nix";
}
