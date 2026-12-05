# nixos-config — NixOS with the Kali Linux desktop

[🇫🇷 Français](README.fr.md) · 🇬🇧 English

NixOS 26.11 that **really** looks like Kali Linux: the desktop is built from Kali's
official packages (`kali-themes`, `kali-menu`, `kali-defaults`), plus **every Kali tool
available in nixpkgs** (~270) and a **software center** to install apps in one click.

For a PC with integrated graphics or an NVIDIA card, alone or next to Windows installed on another disk.
Based on [joblinours](https://github.com/joblinours/NixOS_config)' config.

> Code comments and the user-facing messages of the scripts are in French.

| Setting | Value |
|---|---|
| Host / user | chosen at install time (default `kali`㉿`kali`, like Kali), stored in `settings.nix` |
| Boot | "Link Start" boot animation (Plymouth); NixOS / Windows boot menu (Windows on another disk is left intact) |
| Desktop | XFCE with Kali's interface: Kali-Dark theme, dragon menu with Kali categories, qterminal, Kali's zsh, Kali login screen |
| Tools | ~270 Kali tools, sorted into the menu categories (01 - Reconnaissance → 16 - Services) |
| Apps | "Software" app store + Flathub (Discord, Spotify, OBS…) |
| Network | DHCP; Cloudflare DNS enforced (1.1.1.1, 1.0.0.1, 2606:4700:4700::1111, ::1001) |
| Disk | the one chosen at install time (other disks untouched), zstd-compressed btrfs, compressed RAM swap (zram) |
| Graphics | integrated Intel or AMD GPU (Mesa), or NVIDIA (NVIDIA driver, detected at install time) |
| Boot | Secure Boot with lanzaboote, keys generated on the machine |

## Layout

```
flake.nix               inputs (nixpkgs, home-manager, disko, lanzaboote)
settings.nix            user, host, disk, NVIDIA card (written by install.sh)
hosts/machine/          default.nix (disk, options) + hardware-configuration.nix
modules/
  common.nix            nix, boot, locale, keyboard, accounts, trimming
  secure-boot.nix       Secure Boot (lanzaboote, per-machine keys)
  boot-splash.nix       "Link Start" boot animation (Plymouth)
  network.nix           DHCP + Cloudflare DNS
  disk.nix              system disk partitioning (disko)
  dual-boot.nix         Windows (other disk) in the boot menu, reboot-windows
  fond-anime.nix        animated wallpaper (tunnel, videos, Wallpaper Engine) + Steam
  linux-base.nix        basic commands, NixOS-style apt, Kali box, Claude Desktop
  desktop.nix           sound, Bluetooth, integrated GPU, fonts
  nvidia.nix            NVIDIA driver (recent: open modules; GTX 9xx/10xx: 580 branch)
  xfce.nix              XFCE + Kali interface (theme, menu, defaults, LightDM)
  software-center.nix   "Software" app store + Flathub
  kali-tools.nix        every Kali tool found in nixpkgs, by category
  pentest.nix, dfir.nix core security tools
  virtualisation.nix    Docker, socket-activated
  security.nix          firewall (nothing inbound)
  apps.nix              Firefox, mpv, PDF reader…
  network-tools.nix     dig, traceroute, mtr, httpie, WireGuard, OpenVPN…
  dev.nix               C/C++, Rust, Python, Node, Go, Java
  auto-upgrade.nix      weekly upgrade
home/user.nix           zsh (Kali's .zshrc), aliases, git
home/xfce.nix           Kali panel, theme, wallpaper, shortcuts
pkgs/kali-themes        Kali's kali-themes package (themes, icons, wallpapers, defaults)
pkgs/kali-menu          Kali's kali-menu package (01 - Reconnaissance… categories)
pkgs/kali-zshrc         Kali's .zshrc (kali-defaults package)
pkgs/kali-wallpapers    every Kali wallpaper (2019.4 → 2026, BackTrack…)
pkgs/link-start-plymouth  the boot animation (Plymouth script + generated images)
scripts/                install.sh, test.sh
```

## Before installing

1. **The chosen disk is wiped entirely.** `install.sh` lists the disks and flags those holding Windows; other disks are untouched. Back up first.
   **Windows alongside**: see [Windows and NVIDIA](#windows-and-nvidia), especially the **BitLocker recovery key** to write down before touching Secure Boot.
2. **Secure Boot** is handled by the config (see [Secure Boot](#secure-boot)), but the **first** boot is not signed yet. Before installing, put the BIOS in **Setup Mode** (or disable Secure Boot). `install.sh` checks and warns you.
3. Keyboard: the config uses a **Belgian** AZERTY layout (`be`). For French AZERTY, replace `be-latin1` and `be` with `fr` in `modules/common.nix`; for QWERTY use `us`.
4. **Disk space**: about 25 GB uncompressed (≈ 12 GB for the system, ≈ 12 GB for the Kali tools); less on disk thanks to btrfs compression. Without the Kali tools: `machine.kaliTools.enable = false;` in `hosts/machine/default.nix`.

The **user name** and **host name** are asked by `install.sh` (stored in `settings.nix`, editable later).

## Install

Write the NixOS ISO to a USB stick **in DD mode** (Rufus: "Write in DD Image mode"; or balenaEtcher). In Rufus' ISO mode the ISO stops in "emergency mode" (`Expecting device /dev/disk/by-label/nixos-…`). Boot the NixOS ISO (26.11 recommended) in UEFI mode (NVIDIA card and black screen: pick the `nomodeset` entry in the ISO menu), connect to the network (`nmtui` for Wi-Fi), **switch the keyboard to the config's layout** (`sudo loadkeys be-latin1`, otherwise the passwords typed during install won't match), get this repository (`git clone` or a USB stick), then:

```bash
sudo bash scripts/install.sh
```

The script asks for the **user name**, **host name** and the **disk** to install on, detects the hardware and the NVIDIA card, asks you to type `OUI` (French for "yes"), installs, **asks for the user and `root` passwords** (no password is stored in this repository), then copies the config to `~/nixos-config`. Reboot, log in with your user, and run:

```bash
bash ~/nixos-config/scripts/test.sh
```

**Machine already installed with an older version of this config**: before the first `rebuild`, put your current user name and host name in `settings.nix` (otherwise a new `kali` user would be created), then `git add settings.nix`.

## Kali interface

Everything comes from Kali's official repositories (gitlab.com/kalilinux), pinned to a fixed revision:

- **Theme** Kali-Dark (GTK + window borders), **Kali Purple's purple icons** (Flat-Remix-Purple-Dark, with the purple dragon), Cantarell + Fira Code fonts. Kali's blue icons and the Kali-Purple themes are still available in Settings → Appearance.
- **Whisker menu with the dragon** and Kali's categories: every installed tool shows up in its category by itself.
- **Kali panel**: menu, show desktop, files, editor, browser, terminals, software center, workspaces 1 2 3 4, windows, cpu/mem/swap/net, VPN IP (click to copy), sound, notifications, battery, clock.
- **qterminal** with the Kali-Dark color scheme, and **Kali's .zshrc**: `┌──(kali㉿kali)-[~]`, `Ctrl+P` toggles the one-line prompt.
- Kali's **login screen**, shortcuts and screenshot script.
- **Every Kali wallpaper** (~125, 2019.4 to 2026, plus BackTrack and old Kali ones), named `year-name`, in **`~/Images/Fonds Kali`** (a shortcut to `/run/current-system/sw/share/backgrounds/kali`). Right-click the desktop → Desktop Settings → Folder: that folder.

Customize:

- **Your own wallpaper**: copy your image to `home/wallpaper.jpg` (or `.png`), `git add home/wallpaper.*`, then `rebuild`.
- **Panel at the top** like stock Kali: `barreEnBas = false;` at the top of `home/xfce.nix`.
- After the first `rebuild` from an older config: `xfce4-panel -r` (or log out and back in).
- Update the Kali files: change `rev` + `hash` in `pkgs/kali-*/package.nix` (`nix build .#kali-themes` prints the right hash).

## Kali tools

`modules/kali-tools.nix` installs the ~270 Kali tools that exist in nixpkgs (metasploit, sqlmap, hydra, aircrack-ng, netexec, responder, bettercap, impacket, bloodhound-py, nuclei, ffuf, gobuster, ghidra, radare2, autopsy, volatility…), grouped like Kali's menu.

- Remove a tool: delete its name in `modules/kali-tools.nix`. Remove all: `machine.kaliTools.enable = false;`.
- Not in nixpkgs (beef-xss, sliver, spiderfoot, empire, veil, wifiphisher…): use them through [Exegol](https://exegol.com) (Docker).
- `wapiti` is broken in nixpkgs (26.05 and 26.11), so it is commented out in `modules/pentest.nix`.

## Secure Boot

Secure Boot uses [lanzaboote](https://github.com/nix-community/lanzaboote): the kernel and initrd are signed with **keys generated on your machine** (`/var/lib/sbctl`, root-only, never in this repository). Microsoft's keys are kept so that option ROMs (GPU, network cards) and firmware keep booting.

1. **BIOS in Setup Mode**, before or after installing. On a ThinkPad: `F1` at boot → Security → Secure Boot → **Reset to Setup Mode** (or **Clear All Secure Boot Keys**), then Secure Boot **On**. On an **MSI** board: Del → F7 → Settings → Security → Secure Boot → Secure Boot Mode = **Custom** → Key Management → **Provision Factory Defaults = Disabled** (otherwise MSI restores its keys) then **Delete All Secure Boot Variables**. Elsewhere: "Delete all keys", "Clear Secure Boot keys" or "Custom mode".
   `shim protocols not found` when booting the USB stick: the BIOS is not in Setup Mode yet.
2. **First boot**: NixOS boots unsigned, generates the keys and prepares their enrollment (`generate-sb-keys`, `prepare-sb-auto-enroll`).
3. **Reboot**: the boot menu enrolls the keys into the firmware (if it is in Setup Mode), and Secure Boot is on.
4. Check:

```bash
sudo sbctl status
bootctl status | grep "Secure Boot"
```

`sbctl status` should show `Setup Mode: ✓ Disabled` and `Secure Boot: ✓ Enabled`.

- **Already installed machine**: `rebuild` is enough (lanzaboote replaces systemd-boot and the keys are generated right away). Then put the BIOS in Setup Mode and reboot.
- **Disable**: `machine.secureBoot.enable = false;` in `hosts/machine/default.nix`, `rebuild`, then turn Secure Boot off in the BIOS.
- **Back up the keys** (to reinstall without going through the BIOS again): `sudo tar czf sbctl-keys.tar.gz -C /var/lib sbctl`, and keep it off the machine, somewhere safe.
- Editing the kernel command line from the boot menu is disabled (it would bypass Secure Boot).

## Boot animation

From the end of the BIOS to the login screen (≈ 19 s), following the steps of the login scene: **LINK START** on black, three small circles on white, a **burst of vivid colors**, a **senses check** (big rings "Toucher… OK", then a column of 5 rings turning green), **Langue → Français**, **Identification** (account and password typed), **character registration** (your name, OUI/NON), a grey **"Bienvenue dans NixOS !"** with a zoom, then a **blue light tunnel** and **Bienvenue, \<user\>** (shown in French). Original drawings (nothing taken from the series). On shutdown: "DÉCONNEXION" over the tunnel. Original work (Plymouth) in the colors of the scene; the images are generated at build time.

- With an NVIDIA card its driver is loaded at the very start of boot, so the animation shows without a cut.
- **Matching login screen**: the same blue tunnel as background (set as soon as the display starts, to avoid a black screen), translucent blue frame with a cyan border (`Link-Start` GTK theme).
- **Shutdown / reboot**: a full-screen video played in the session right before the display stops: the tunnel played backwards, **DÉCONNEXION**, "À bientôt" (or "Redémarrage… à tout de suite"), then a fade to black (≈ 4 s). Shutdown waits for it through a logind "delay" inhibitor (`link-start-deconnexion`, started with the session).
- The login screen waits for it to finish (no earlier than 23 s after the kernel starts): `machine.bootSplash.dureeMin` (0 = no wait).
- World name: `machine.bootSplash.monde = "…";` ("Bienvenue dans … !", NixOS by default).
- No black screen before the login screen: as on Debian/Kali, LightDM stops the animation when it takes over the display (otherwise `plymouth-quit` stopped it too early).

- Change the phrase: `machine.bootSplash.phrase = "...";` in `hosts/machine/default.nix`. Disable: `machine.bootSplash.enable = false;`.
- Try it without rebooting: `sudo plymouthd; sudo plymouth show-splash; sleep 8; sudo plymouth quit`.

## Windows and NVIDIA

**Windows on another disk** is left untouched and added to the NixOS **boot menu** (5 seconds to choose, NixOS by default). On every boot, the `windows-boot-sync` service copies Windows' boot files (`EFI/Microsoft`, signed by Microsoft, so Secure Boot is fine) from the Windows EFI partition: it shows up **from the 2nd boot on** and stays current after Windows updates.

- `reboot-windows` (or Menu → **Redémarrer sous Windows**): reboots into Windows once; NixOS stays the default.
- Windows partitions are readable from NixOS, **read-only** (no risk to Windows): `/mnt/windows` (system disk), `/mnt/windows-<name>` (others).
- Or the firmware boot menu at power-on (F11 on MSI, F8 on ASUS, F12 elsewhere).
- **BitLocker**: changing the Secure Boot keys (Setup Mode) can make Windows ask for its **recovery key** on the next boot. Write it down **before**: at https://aka.ms/myrecoverykey or in Windows with `manage-bde -protectors -get C:` (admin command prompt). Once entered, Windows won't ask again.
- Windows keeps booting with Secure Boot on: Microsoft's keys are kept.
- A Windows update may put itself first in the boot order: fix it in the BIOS, or `sudo efibootmgr` (list) then `sudo efibootmgr -o XXXX,YYYY` ("Linux Boot Manager" first).
- Stale boot entry from a wiped Linux (Kali…): `sudo efibootmgr` to find it, `sudo efibootmgr -b XXXX -B` to delete it.

**NVIDIA card**: `install.sh` detects it and picks the driver (`nvidia` in `settings.nix`):

| Card | `nvidia =` | Driver |
|---|---|---|
| GTX 16xx, RTX 20xx and newer | `"recente"` | NVIDIA, open kernel modules |
| GTX 9xx, 10xx | `"ancienne"` | NVIDIA, 580 branch |
| none / older | `"aucune"` | integrated GPU, or nouveau |

- No MOK signing like on Kali: the NixOS kernel does not check module signatures, so the driver loads with Secure Boot on.
- The (unfree) NVIDIA driver is not in the NixOS binary cache: it is compiled on the machine at install time and on each kernel update (a few minutes).
- Optimus laptop (integrated + NVIDIA): `prime` is filled in automatically; the display runs on the integrated GPU and `nvidia-offload <program>` runs a program on the NVIDIA card.
- Check: `nvidia-smi`. Settings: Menu → **NVIDIA X Server Settings**.

## Animated wallpaper (Wallpaper Engine)

By default every screen shows the Wallpaper Engine wallpaper **"Kirito x Asuna / Sword Art Online [4K]"** (Workshop [3463520581](https://steamcommunity.com/sharedfiles/filedetails/?id=3463520581), by asukikoori); if it can't be found (no Wallpaper Engine), the blue tunnel from the boot animation loops instead. The wallpaper itself is not copied into this repository (it belongs to its author): it is read from where Steam downloaded it. **Menu → Fond d'écran animé** to change it, or: `fond-anime tunnel` (default), `fond-anime ~/Videos/bg.mp4` (any video or GIF, looping), `fond-anime we 1234567890` (a **Wallpaper Engine** wallpaper from Steam), `fond-anime off` (static wallpaper).

- The choice is kept and restored on every login. While an animated wallpaper runs, the XFCE desktop is paused: the **desktop icons** (Home, File System, Trash, `~/Desktop` contents) are drawn over the wallpaper by `icones-bureau` (double-click to open); the desktop right-click menu comes back with `fond-anime off`.
- **Wallpaper Engine** is a paid Steam app (Windows), played on Linux by `linux-wallpaperengine`. Wallpapers and engine assets are looked up **in Windows' Steam** (Windows disk mounted read-only at `/mnt/windows`) and in NixOS' Steam: if Wallpaper Engine and the wallpaper are installed on Windows, nothing to do. Otherwise, in NixOS' Steam: Settings → Compatibility → enable Steam Play (Proton), install Wallpaper Engine, subscribe to the wallpaper. A hand-copied wallpaper folder (`project.json` + `scene.pkg`): `fond-anime we ~/path/to/folder`. Shortcuts: **Super+F** to choose, **Super+Shift+F** to stop the animated wallpaper (emergency). If the Wallpaper Engine wallpaper does not show (the tunnel replaces it, with a notification): **`fond-anime diag`** shows what was found (Windows disk, Steam, Wallpaper Engine, the wallpaper) and the last error.
- Another default: `machine.fondAnime.parDefaut = "tunnel";` (or `"off"`, a video path, `"we:<id>"`); remove it all (Steam included): `machine.fondAnime.enable = false;` (in `hosts/machine/default.nix`).

## Linux commands, `apt` and the Kali box

The usual Kali/Debian commands are there: `ifconfig`, `netstat`, `killall`, `vim`, `zip`, `rsync`, `screen`, `tldr`, `man`, `lshw`, `smartctl`, `gparted`, NTFS (Windows disk), exFAT…

NixOS does not use apt, but **`apt` (and `apt-get`) still works**, the NixOS way: `apt install vlc` installs it for you right away, `apt remove`, `apt search`, `apt show`, `apt list --installed`, `apt update`/`upgrade` (runs `maj`), `apt autoremove` (cleanup). Messages are in French.

A package **not in NixOS** (Kali-specific): `apt install` offers to install it in the **Kali box**, a real Kali (distrobox + Docker) with the real apt; its commands go to `~/.local/bin` and its apps to the menu. `kali` opens a shell in that box. To make something a permanent part of the system, add it to `modules/apps.nix` instead.

## Apps

Google Chrome, Discord, Spotify, VS Code, VLC, Tor Browser, Firefox and mpv are installed.

- **Snapchat** has no Linux app: its menu entry opens the web version in an app window.
- **Claude Desktop**: Anthropic's official Linux build (beta) is a Debian/Ubuntu package. Run `installer-claude-desktop` once (or Menu → Installer Claude Desktop): it installs it in the Kali box from Anthropic's official apt repository (signing key checked), with a menu entry. Updates go through `maj`.

## Installing apps (software center)

**Menu → Software** (or the panel icon): search for an app, click **Install**, and it appears in the menu. Apps come from [Flathub](https://flathub.org), which is added automatically on first boot. No `rebuild` needed.

From a terminal: `flatpak search discord`, `flatpak install flathub com.discordapp.Discord`.

Anything that should be part of the system (CLI tools, services) is better added to the `.nix` files (see below).

## Day to day

| Need | Command |
|---|---|
| Apply a config change | `rebuild` |
| **Update everything** (config from GitHub + software) | `maj` |
| Update software only | `cd ~/nixos-config && nix flake update && rebuild` |
| Roll back | pick a previous generation in the boot menu |
| Change a password | `passwd`, `sudo passwd root` |
| Install a desktop app | Menu → Software |
| Add a program to the system | add it to `modules/apps.nix`, then `rebuild` |

- Windows key: menu. `Ctrl+Alt+T`: terminal. `Print`: screenshot. `Super+E`: files. `Super+L`: lock.
- The system upgrades itself weekly; the new version is activated on the next boot (`journalctl -u auto-upgrade-hebdo`).
- Cleanup is automatic: generations older than 7 days are deleted, logs capped at 200 MB, weekly TRIM.
- Docker does not run until you type a `docker` command.

## Re-enabling what was removed

- Printing: uncomment `services.printing.enable` in `modules/desktop.nix`.
- SSH server: commented block in `modules/security.nix` (key-only).
- Static IP set on the machine rather than through a DHCP reservation: right-click the network icon → Edit Connections → IPv4 → Manual. Cloudflare DNS still applies.

## Credits

Secure Boot: [lanzaboote](https://github.com/nix-community/lanzaboote) (GPL-3.0). Themes, icons, menu and zshrc: [Kali Linux](https://gitlab.com/kalilinux/packages) (GPL). Kali Linux is a trademark of OffSec; this project is not affiliated with or endorsed by OffSec.
