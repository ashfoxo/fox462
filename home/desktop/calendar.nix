# Calendar: Merkuro editing the EteSync calendar on fox-red, through
# etesync-dav, a local CalDAV bridge (localhost:37358). Merkuro propagates
# akonadi and kdepim-runtime, so it is the only package needed.
# Unsandboxed: akonadi needs DBus and its own server.
{ pkgs, ... }:
{
  home.packages = [ pkgs.kdePackages.merkuro ];   # binary: merkuro-calendar

  # The bridge. Add the account once at http://localhost:37358, then point
  # Merkuro's CalDAV account at http://localhost:37358/.
  services.etesync-dav = {
    enable = true;
    serverUrl = "https://etesync.emberfox.net/";
  };
}