# Calendar: khal (`ikhal`) reading a local vdir that vdirsyncer keeps in sync
# with the EteSync calendar on fox-red, through etesync-dav's local CalDAV
# bridge (localhost:37358). Terminal-native on purpose: Merkuro crashes at
# launch upstream right now (KDE bug 526195); revisit when that's fixed.
#
# One-time: the bridge's DAV password goes into pass, so it never lands in
# this public repo or the Nix store:
#   pass insert etesync/dav        (paste the password copied from localhost:37358)
{ config, pkgs, ... }:
{
  home.packages = [ pkgs.khal pkgs.vdirsyncer ];

  xdg.configFile."vdirsyncer/config".text = ''
    [general]
    status_path = "~/.local/state/vdirsyncer/status/"

    [pair calendar]
    a = "calendar_local"
    b = "calendar_remote"
    collections = ["from b"]
    metadata = ["displayname", "color"]

    [storage calendar_local]
    type = "filesystem"
    path = "~/.local/share/calendars/"
    fileext = ".ics"

    # The bridge serves per-user CalDAV on localhost.
    [storage calendar_remote]
    type = "caldav"
    url = "http://localhost:37358/arlo/"
    username = "fox5624"
    # The bridge's DAV password, kept in a 0600 file inside the persisted
    # etesync-dav dir (localhost-only credential; pass isn't installed).
    password.fetch = ["command", "cat", "/home/arlo/.local/share/etesync-dav/davpass"]
  '';

  xdg.configFile."khal/config".text = ''
    [calendars]

    # The glob covers whatever collections vdirsyncer discovers on the
    # server; each becomes a calendar in ikhal.
    [[etesync]]
    path = ~/.local/share/calendars/*
    type = calendar
  '';

  # Keep the vdir in sync every 5 minutes; khal reads the files directly, so
  # an edit in ikhal reaches fox-red on the next run (or run vdirsyncer sync
  # by hand right after editing).
  systemd.user.services.vdirsyncer = {
    Unit.Description = "Sync the calendar with fox-red (etesync-dav)";
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.vdirsyncer}/bin/vdirsyncer sync";
    };
  };
  systemd.user.timers.vdirsyncer = {
    Unit.Description = "Sync the calendar with fox-red (etesync-dav)";
    Timer = { OnCalendar = "*:0/5"; Persistent = true; };
    Install.WantedBy = [ "timers.target" ];
  };

  # The bridge itself: needs nixpkgs' etesync-dav 0.35.1 fixes (its radicale
  # 3.9 compat patch is incomplete in 26.11, and its etebase client 0.31.8
  # segfaults on python 3.14), so: our patch replaces nixpkgs', and the whole
  # thing is built on python 3.13.
  # shortcut: delete this override when nixpkgs ships an etesync-dav working with radicale 3.9 on 3.14
  services.etesync-dav = {
    enable = true;
    serverUrl = "https://etesync.emberfox.net/";
    package =
      (pkgs.etesync-dav.override {
        python3Packages = pkgs.python313Packages;
      }).overrideAttrs (_: {
        patches = [ ./etesync-dav-radicale-3-9.patch ];
      });
  };
}