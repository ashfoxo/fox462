# fox-amber

The laptop (Intel, Dell Latitude). On the network it goes by the generic
name `workstation`, so a mobile machine blends into whatever network it
joins. Because that doesn't match its flake output, rebuild it by name:

```bash
sudo nixos-rebuild switch --flake .#fox-amber   # or `boot` to apply at next boot
```

Almost everything here comes from `modules/personal.nix`, the bundle any
personal machine imports. This folder only says what's specific to this
laptop: its hardware, its backup bucket, the update check and `nix-ld`.
Another personal machine would import the same bundle and get everything
below except the laptop-only parts, which are marked.

## Disk and boot

**A root wiped every boot.** The disk is LUKS-encrypted btrfs with three
subvolumes (`@root`, `@nix`, `@persist`). At each boot `@root` is
moved aside and replaced with an empty one, and only what's listed in
`modules/impermanence.nix` survives. Old roots are kept for a day in case
something should have been persisted (`modules/root-wipe.nix`). The disk
unlocks with a YubiKey (FIDO2) or the passphrase.

**A home that forgets.** `/home/arlo` is a tmpfs, empty at every boot. Only
the folders listed in `modules/ephemeral-home.nix` survive; they live in
`/persist/home/arlo`.

**The YubiKey as a dead man's switch.** Pull it and the screen locks after a
second; if it isn't back within 10 seconds the machine powers off.
`sudo yubikey-away` pauses the power-off (not the lock) until the key is
back. `Super + Ctrl + Shift + Esc` powers off at once, key or no key
(`modules/core/yubikey-removal.nix`).

## Desktop

[Hyprland](https://hypr.land), configured in Lua (`home/desktop/hypr/`), with
a Quickshell bar and notifications, fuzzel, hyprlock and hypridle. Everything
is coloured from one palette, `lib/palette.nix`, which also colours Qt apps
(through qt6ct), the PDF viewer and Jellyfin's web UI. greetd logs straight
into Hyprland and Hyprland locks itself, so the lock screen is the login.

The default apps are keyboard-driven too: yazi for files (a scratchpad on
`Super + E`), zathura, imv and mpv. `Super + /` shows a cheat sheet read
from the running compositor's keybinds, so it can't go out of date.

## VMs

Apps are grouped by trust into small virtual machines
([microvm.nix](https://github.com/microvm-nix/microvm.nix), `modules/vms.nix`),
in the spirit of Qubes. Each VM's windows appear on the normal desktop
through waypipe, over vsock rather than a network. The host puts the VM's
name in front of each title and colours its border, so a VM can't pass a
window off as another's.

| VM | What runs there | Network |
| --- | --- | --- |
| `untrusted` | A disposable Mullvad Browser; every link opened on the host lands here | via `sys-vpn` |
| `personal` | Logged-in browsing and Matrix (LibreWolf, Element), on a small disk image | via `sys-vpn` |
| `torrent` | qBittorrent | via `sys-vpn` |
| `calls` | Telegram, Vesktop and Zoom, with the webcam and audio passed in | direct, outside Mullvad |
| `portal` | A private window for Wi-Fi captive portals | direct |
| `sys-net` | Owns the Wi-Fi card (PCI passthrough) | the uplink |
| `sys-vpn` | Owns a Mullvad WireGuard tunnel; its only way out | Mullvad |

A VM keeps nothing between boots unless it has a disk image. The VMs reach
the internet only through `sys-net`, so the host's own network stack never
handles the Wi-Fi card. `sys-vpn` checks its kill switch at every start and
the desktop raises an alert if that check fails.

What stays on the host runs in [nixpak](https://github.com/nixpak/nixpak)
(bubblewrap) sandboxes (`home/desktop/sandboxes.nix`): the Minecraft launcher
and the health viewer, each with its own fake home, mostly in RAM. Web apps
such as mail each get their own sandboxed Chromium window and profile
(`home/desktop/webapps.nix`).

## Network

The host's own traffic goes through Mullvad, apart from a plain Firefox kept
outside it on purpose. [NetBird](https://netbird.io) connects the machines and
the servers, with inbound connections blocked except Syncthing's port.
Wi-Fi MAC addresses are randomised per network.

## Hardening

- `sudo` wants the YubiKey PIN and a touch, or the password, every time,
  with no cached session.
- No SSH server, and no text logins on the other consoles.
- New USB devices are blocked until allowed (`modules/core/usbguard.nix`,
  which explains how to allow one).
- Kernel pointer and `dmesg` leaks are closed, core dumps are off, and kernel
  modules can't load once boot is done.
- User accounts are immutable; their password hashes come from encrypted
  secrets.

## Backups

Nightly [restic](https://restic.net) to the Scaleway bucket `bagger-amber`,
encrypted client-side, keeping 7 daily, 4 weekly, 6 monthly and 1 yearly
snapshots (`modules/services/restic.nix`). The bar shows when the last one
succeeded. The bucket key can't delete old versions; check that with
`sudo bash scripts/check-backup-key.sh /run/secrets/rendered/restic-s3-env bagger-amber`.

## Update check (laptop only)

Every 6 hours, as the user and never as root, it checks whether the flake's
inputs have moved and sends a notification if they have. It builds nothing
and leaves the repo alone. The bar shows its state (`modules/services/auto-update.nix`).

## Generated notes (laptop only)

Daily and after every commit, as the user, it renders an inventory of the
flake (hosts, services, backups, secret names, timers) as Markdown. Nothing
is uploaded: the bar offers each changed note to copy and paste into a notes
app by hand (`modules/services/fox-docs.nix`).

## Small tools

| Command | What it does | Where |
| --- | --- | --- |
| `Super + Shift + R` | Records a voice note and transcribes it offline with whisper.cpp; `transcribe FILE` does an existing file | `home/desktop/voicenotes.nix` |
| `health` | Your watch data (Gadgetbridge from `~/sync`, plus the Garmin backfill) as a page in RAM with no network requests | `home/desktop/health/` |
| `health-map` | Downloads the OpenStreetMap area around your recent workouts for `health` (the one step that goes online, via Mullvad) | `home/desktop/health/` |
| `health-backfill` | One-off copy of your Garmin Connect history via Garmin's Personal API (key in `pass` at `garmin/personal-api-key`); resumable | `home/desktop/health/` |
| `copper pull` / `copper done` | Fetches fox-copper's DVD rips into `~/copper` (for Filen) and `~/drop` (for Jellyfin), then clears them | `home/desktop/copper.nix` |

Also:

- **`health`'s Training chart** takes its idea from
  [GoldenCheetah](https://www.goldencheetah.org/)'s Performance Manager, but
  no code comes from it; the formulas are the published ones. Load per workout
  is Banister's TRIMP (Morton, Fitz-Clarke & Banister, 1990). Fitness and
  fatigue are the 42- and 7-day exponentially weighted averages of that load,
  from Banister's fitness-fatigue model (1975) as popularised by Coggan's
  CTL/ATL. Efficiency is Friel's efficiency factor (speed ÷ heart rate) on
  easy runs.
- **`~/sync`** is the same on every device, the phone included, kept in step
  by Syncthing over NetBird, with fox-red holding an always-on copy.
- **`~/drop/{Music,Audiobooks,Movies,TV}`** sends new media to fox-red, which
  files it nightly ([fox-red § How it fits together](../fox-red/README.md#how-it-fits-together)).
- **Filen**'s desktop client runs in the session (`home/desktop/filen.nix`).
- **A C toolchain** with clangd and sanitizers (`home/desktop/dev.nix`).

## Per-machine options

`modules/options.nix` defines a small `fox.*` interface, so a machine can say
what's different without touching shared files:

```nix
fox.backup.repository = "s3:https://s3.fr-par.scw.cloud/my-bucket/my-host";
fox.desktop.monitors = [
  { output = "DP-2"; mode = "3440x1440@59.97"; position = "0x0"; scale = 1; }
  { output = "DP-1"; disabled = true; }
];
fox.desktop.lockAfter = 600;   # seconds idle before the screen locks
```

Other options cover extra Hyprland environment variables, which screen the
bar goes on and the host name in its prompt, and extra GPU device nodes for
the sandboxes.

**Adding another personal machine:** create `hosts/<name>/default.nix` that
imports `modules/personal.nix` and a generated `hardware-configuration.nix`,
and sets `networking.hostName` (the same as `<name>` lets a plain
`--flake .` find it). Then add one line to `nixosConfigurations` in
`flake.nix`.

## Secure Boot

The laptop boots with Secure Boot on, using its own keys instead of
Microsoft's ([lanzaboote](https://github.com/nix-community/lanzaboote),
`modules/boot.nix`). Every boot entry is signed on each rebuild, so a kernel
or initrd swapped on `/boot` won't boot.

One-time setup on a new machine (menu names are a Dell Latitude's):

1. Rebuild. This creates the keys in `/var/lib/sbctl` and signs the boot
   files. `sudo sbctl verify` should list the `.efi` files under
   `/boot/EFI/Linux` and `/boot/EFI/BOOT` as signed.
2. Reboot once with Secure Boot still off, to check it boots.
3. In the firmware (F2 at the logo): set an **Admin Password** (Security),
   then under Secure Boot → Expert Key Management turn on **Custom Mode** and
   **Delete All Keys**. That puts the firmware in Setup Mode.
4. Boot NixOS and run `sudo sbctl enroll-keys --tpm-eventlog`. This enrolls
   only your keys, plus the checksums of the option ROMs this machine
   actually loads. If sbctl refuses because of option ROMs, use
   `--microsoft` instead.
5. Back in the firmware, turn **Secure Boot Enable** on. After booting,
   `bootctl status` shows `Secure Boot: enabled (user)`.

Keep the Admin Password somewhere safe: without it Secure Boot can't be
turned off or re-keyed, and Dell can't reset it on most models.

If it won't boot after an update, pick an older generation in the boot menu
(they're all signed). If nothing boots, enter the firmware with the Admin
Password and turn Secure Boot off.

## Secrets

`secrets/secrets.yaml` at the repo root, encrypted to the shared personal
secrets key, which lives root-only at `/persist/var/lib/sops-nix/secrets_ed25519`.
Edit with `./sops.sh secrets/secrets.yaml`. fox-amber's own Scaleway key is
the `fox-amber-s3-*` entries (`fox.backup.s3SecretPrefix`).
