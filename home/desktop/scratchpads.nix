# Scratchpads: hidden workspaces that slide over whatever you're on.
# Plain list, like session-vars.nix. One place for all of them:
#   - hyprland.nix writes it to ~/.config/hypr/arlo/scratchpads.lua, which
#     binds.lua (the keys) and rules.lua (the window rules) read
#   - quickshell.nix passes it to the bar (the tags and the chat menu)
#
# Fields:
#   name   the scratchpad, and its tag on the bar
#   key    Super + key
#   class  window class, as a regex that must match the whole class
#          (hyprctl clients shows it)
#   title  optional: window title regex, for apps with no usable class
#   cmd    how to start it; pressing the key starts it if it isn't running
#   size   optional: part of the screen it takes, 0.75 if left out
#   autostart  optional: start it hidden at login (chat apps always do)
#
# Chat apps (chat = true) also start hidden at login, sit behind the bar's
# chat menu instead of each getting a tag, and have their notifications
# collected there. `notify` matches their notifications' app name (regex,
# any case); `notifyBody` matches the text instead, for web apps, whose
# notifications all come from "Chromium" with the site on the first line.
[
  { name = "term";  key = "grave"; class = "^dev\\.arlo\\.scratchterm$";
    cmd = "ghostty --class=dev.arlo.scratchterm --gtk-single-instance=false"; }
  { name = "vault"; key = "B"; class = "^bitwarden$"; cmd = "bitwarden"; autostart = true; }
  { name = "music"; key = "M"; class = "^dev\\.arlo\\.music$";
    cmd = "ghostty --class=dev.arlo.music --gtk-single-instance=false -e kew"; }
  { name = "notes"; key = "N"; class = "^md\\.obsidian\\.Obsidian$"; cmd = "obsidian"; autostart = true; }
  { name = "files"; key = "E"; class = "^dev\\.arlo\\.files$";
    cmd = "ghostty --class=dev.arlo.files --gtk-single-instance=false -e yazi"; }
  { name = "top";   key = "P"; class = "^dev\\.arlo\\.top$"; size = 0.9;
    cmd = "ghostty --class=dev.arlo.top --gtk-single-instance=false -e btop"; }
  { name = "cal";   key = "A"; class = "^dev\\.arlo\\.cal$";
    cmd = "ghostty --class=dev.arlo.cal --gtk-single-instance=false -e ikhal"; }
  { name = "torrent"; key = "D"; class = "^org\\.qbittorrent\\.qBittorrent$"; cmd = "vm-open torrent 7 qbittorrent"; }  # the torrent VM
  # Tuta web app (webapps.nix), matched on its site.
  { name = "mail"; key = "T"; class = ".*app\\.tuta\\.com.*"; cmd = "webapp-tuta"; }

  # Chat in the terminal (apps.nix). chat = true: hidden at login, collected
  # in the bar's +chat menu. First run: log in inside the scratchpad — tg
  # prompts, discordo shows a Password tab, `instagram-cli auth login --username`.
  { name = "tg";      key = "C"; class = "^dev\\.arlo\\.tg$"; chat = true;
    cmd = "ghostty --class=dev.arlo.tg --gtk-single-instance=false -e tg"; }
  { name = "discord"; key = "G"; class = "^dev\\.arlo\\.discord$"; chat = true;
    cmd = "ghostty --class=dev.arlo.discord --gtk-single-instance=false -e discordo"; }
  { name = "insta";   key = "H"; class = "^dev\\.arlo\\.insta$"; chat = true;
    cmd = "ghostty --class=dev.arlo.insta --gtk-single-instance=false -e instagram-cli chat"; }
]
