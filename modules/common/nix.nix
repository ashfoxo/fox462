# Nix settings every machine gets, personal and server.
{
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "daily";
    # 30 days, not 7: deploys and laptop updates land weeks apart, and at 7d
    # the daily GC left only the current generation to roll back to.
    # configurationLimit (boot.nix, fox-red/default.nix) is the real cap.
    options = "--delete-older-than 30d";
  };
}
