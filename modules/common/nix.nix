# Nix settings every machine gets, personal and server.
{
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "daily";
    # 7 days: enough to roll back a bad deploy noticed within a few days.
    # A week after the last deploy only the running generation is left.
    # 30 days held two releases at once and filled fox-red's 40 GB disk
    # during the 26.11 upgrade (2026-11-28).
    options = "--delete-older-than 7d";
  };
}
