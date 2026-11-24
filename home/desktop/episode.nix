# `episode FILE.txt`: read a walk-episode script aloud with piper (offline)
# and leave the audio where drop-sort takes it to Audiobookshelf.
{ pkgs, lib, ... }:
let
  # Pinned by hash, so the voice lives in the Nix store and survives the home wipe.
  base = "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/lessac/medium/en_US-lessac-medium";
  model = pkgs.fetchurl { url = "${base}.onnx"; hash = "sha256-Xv4J5pkCGHgnr2RuGm6dJp3udp+Yd9F7FrG0buqvAZ8="; };
  config = pkgs.fetchurl { url = "${base}.onnx.json"; hash = "sha256-7+GcQXvtBV8taZCCSMa6ZQ+hNbyGiw5quz2hgdq2kKA="; };

  episode = pkgs.writeShellApplication {
    name = "episode";
    runtimeInputs = with pkgs; [ piper-tts ffmpeg coreutils gnugrep ];
    text = ''
      in="''${1:?usage: episode SCRIPT.txt}"
      [ -f "$in" ] || { echo "episode: no such file: $in" >&2; exit 1; }
      name=$(basename "$in" .txt)
      out="$HOME/drop/Audiobooks/fox-den/$name"
      mkdir -p "$out"

      tmp=$(mktemp --suffix=.wav)
      trap 'rm -f "$tmp"' EXIT

      # "(say next)" marks where Tinfoil's parts were joined; it isn't meant to be read aloud.
      grep -vx '(say next)' "$in" | piper -m ${model} -c ${config} -f "$tmp"

      ffmpeg -nostdin -loglevel error -y -i "$tmp" "$out/$name.mp3"

      echo "$out/$name.mp3"
    '';
  };
in
{
  home.packages = [ episode ];
}