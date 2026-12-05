# Les commandes de base de Linux, et `apt` à la façon de NixOS.
#
# NixOS n'utilise pas apt : ses logiciels viennent de nixpkgs. La commande `apt`
# ci-dessous traduit les commandes habituelles :
#   apt install vlc       → installé tout de suite pour toi (nix profile)
#   apt remove vlc        → désinstallé
#   apt search vlc        → recherche dans NixOS
#   apt show vlc          → description, version
#   apt list --installed  → ce que `apt install` a installé
#   apt update / upgrade  → `maj` (config + tous les logiciels)
#   apt autoremove        → ménage des anciennes versions
# Un paquet absent de NixOS (paquet propre à Kali/Debian) : `apt install`
# propose de l'installer dans la **boîte Kali** (distrobox + Docker) : un vrai
# Kali, avec le vrai apt, dont les commandes et applications sont ajoutées au
# système. `kali` ouvre un terminal dans cette boîte.
# `installer-claude-desktop` : Claude Desktop (bêta Linux officielle, dépôt apt
# d'Anthropic) dans la boîte Kali, avec son entrée dans le menu.
{ pkgs, ... }:
let
  # Fonctions partagées : la boîte Kali
  boiteKali = ''
    BOITE=kali
    IMAGE=docker.io/kalilinux/kali-rolling:latest
    boite_existe() {
      distrobox list --no-color 2>/dev/null | awk -F'|' 'NR > 1 { gsub(/ /, "", $2); print $2 }' | grep -qx "$BOITE"
    }
    boite_creer() {
      if ! boite_existe; then
        echo "→ Création de la boîte Kali (une seule fois, quelques minutes)"
        distrobox create --yes --name "$BOITE" --image "$IMAGE"
      fi
    }
    dans_boite() { distrobox enter "$BOITE" -- "$@"; }
    # Ajoute au système les applications (menu) et commandes (~/.local/bin)
    # d'un paquet installé dans la boîte
    exporter() {
      for p in "$@"; do
        while read -r f; do
          case "$f" in
            /usr/share/applications/*.desktop)
              dans_boite distrobox-export --app "$(basename "$f" .desktop)" || true ;;
            /usr/bin/* | /usr/sbin/*)
              dans_boite distrobox-export --bin "$f" --export-path "$HOME/.local/bin" >/dev/null || true ;;
          esac
        done < <(dans_boite dpkg -L "$p" 2>/dev/null | tr -d '\r')
      done
    }
    retirer_export() {
      for p in "$@"; do
        while read -r f; do
          case "$f" in
            /usr/share/applications/*.desktop)
              dans_boite distrobox-export --app "$(basename "$f" .desktop)" --delete || true ;;
            /usr/bin/* | /usr/sbin/*)
              dans_boite distrobox-export --bin "$f" --export-path "$HOME/.local/bin" --delete >/dev/null || true ;;
          esac
        done < <(dans_boite dpkg -L "$p" 2>/dev/null | tr -d '\r')
      done
    }
  '';

  apt = pkgs.writeShellApplication {
    name = "apt";
    runtimeInputs = with pkgs; [
      distrobox
      jq
      gawk
      nh
    ];
    text = ''
      ${boiteKali}
      # `sudo apt …` : installer pour l'utilisateur, pas pour root
      if [ "$(id -u)" = 0 ] && [ -n "''${SUDO_USER:-}" ]; then
        exec sudo -u "$SUDO_USER" -H -- "$0" "$@"
      fi
      export NIXPKGS_ALLOW_UNFREE=1 # Chrome, Discord… : non libres, acceptés comme dans la config
      if nix profile add --help >/dev/null 2>&1; then AJOUT=add; else AJOUT=install; fi

      cmd="''${1:-}"
      [ $# -gt 0 ] && shift
      paquets=()
      tout=0
      for a in "$@"; do
        case "$a" in
          -y | --yes | -q | --quiet | --no-install-recommends | --assume-yes) ;;
          --installed) tout=1 ;;
          -*) ;;
          *) paquets+=("$a") ;;
        esac
      done

      dans_nixos() { nix eval --impure --raw "nixpkgs#$1.name" >/dev/null 2>&1; }
      profil() { nix profile list --json 2>/dev/null | jq -r '.elements | keys[]' 2>/dev/null || true; }

      usage() {
        echo "apt sous NixOS : install | remove | search | show | list --installed | update | upgrade | autoremove"
        echo "Paquets Kali/Debian absents de NixOS : proposés dans la boîte Kali (commande : kali)."
      }

      case "$cmd" in
        install | reinstall)
          [ ''${#paquets[@]} -gt 0 ] || { echo "Usage : apt install <paquet>…" >&2; exit 1; }
          absents=()
          for p in "''${paquets[@]}"; do
            if dans_nixos "$p"; then
              echo "→ $p (NixOS)"
              nix profile "$AJOUT" --impure "nixpkgs#$p"
            else
              absents+=("$p")
            fi
          done
          if [ ''${#absents[@]} -gt 0 ]; then
            echo "✘ Pas dans NixOS : ''${absents[*]}  (nom différent ? apt search <mot>)"
            read -rp "  Les installer dans la boîte Kali (le vrai apt de Kali) ? [o/N] " r
            if [ "$r" = o ] || [ "$r" = O ]; then
              boite_creer
              dans_boite sudo apt-get update
              dans_boite sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "''${absents[@]}"
              exporter "''${absents[@]}"
              echo "✔ Installé dans la boîte Kali : commandes dans ~/.local/bin, applications dans le menu."
            fi
          fi
          ;;
        remove | purge)
          for p in "''${paquets[@]}"; do
            if profil | grep -qx "$p"; then
              nix profile remove "$p"
            elif boite_existe && dans_boite dpkg -s "$p" >/dev/null 2>&1; then
              retirer_export "$p"
              dans_boite sudo apt-get remove -y "$p"
            else
              echo "$p n'a pas été installé avec apt. Logiciel de la config : à retirer dans ~/nixos-config, puis rebuild."
            fi
          done
          ;;
        search)
          nix search nixpkgs "''${paquets[@]}"
          ;;
        show | policy)
          for p in "''${paquets[@]}"; do
            nix eval --impure --json "nixpkgs#$p" \
              --apply 'p: { nom = p.pname or p.name; version = p.version or ""; description = p.meta.description or ""; site = p.meta.homepage or ""; }' \
              | jq -r '"Paquet : \(.nom)\nVersion : \(.version)\nDescription : \(.description)\nSite : \(.site)\n"' \
              || echo "✘ $p : introuvable dans NixOS"
          done
          ;;
        list)
          if [ "$tout" = 1 ]; then
            echo "Installé avec apt (nix profile) :"
            profil | sed 's/^/  /'
            echo "Logiciels du système : définis dans ~/nixos-config ($(find /run/current-system/sw/bin/ -maxdepth 1 | wc -l) commandes)"
            if boite_existe; then echo "Boîte Kali : kali, puis apt list --installed"; fi
          else
            echo "Utilise : apt search <mot>  ou  apt list --installed"
          fi
          ;;
        update)
          echo "NixOS : pas de liste à rafraîchir. « apt upgrade » met tout à jour (commande maj)."
          if boite_existe; then dans_boite sudo apt-get update; fi
          ;;
        upgrade | full-upgrade | dist-upgrade)
          exec maj
          ;;
        autoremove | clean | autoclean)
          nh clean all --keep 3
          ;;
        "" | help | -h | --help)
          usage
          ;;
        *)
          echo "apt $cmd : non géré sous NixOS." >&2
          usage
          exit 1
          ;;
      esac
    '';
  };

  # apt-get et apt-cache : la même commande
  aptComplet = pkgs.runCommand "apt-nixos" { } ''
    mkdir -p $out/bin
    ln -s ${apt}/bin/apt $out/bin/apt
    ln -s ${apt}/bin/apt $out/bin/apt-get
    ln -s ${apt}/bin/apt $out/bin/apt-cache
  '';

  kali = pkgs.writeShellApplication {
    name = "kali";
    runtimeInputs = [ pkgs.distrobox ];
    text = ''
      ${boiteKali}
      boite_creer
      exec distrobox enter "$BOITE" "$@"
    '';
  };

  # Installation officielle d'Anthropic (Debian/Ubuntu), exécutée dans la boîte
  claudeDansKali = pkgs.writeText "claude-desktop-dans-kali.sh" ''
    set -e
    sudo apt-get update
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y curl ca-certificates gnupg
    cle=/usr/share/keyrings/claude-desktop-archive-keyring.asc
    sudo curl -fsSLo "$cle" https://downloads.claude.ai/claude-desktop/key.asc
    # Empreinte publiée par Anthropic (support.claude.com)
    empreinte=$(gpg --show-keys --with-colons "$cle" | awk -F: '/^fpr:/ { print $10; exit }')
    if [ "$empreinte" != 31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE ]; then
      echo "✘ Clé de signature inattendue ($empreinte) : installation annulée." >&2
      sudo rm -f "$cle"
      exit 1
    fi
    echo "deb [signed-by=$cle] https://downloads.claude.ai/claude-desktop/apt/stable stable main" \
      | sudo tee /etc/apt/sources.list.d/claude-desktop.list >/dev/null
    sudo apt-get update
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y claude-desktop
  '';
  installerClaude = pkgs.writeShellApplication {
    name = "installer-claude-desktop";
    runtimeInputs = [ pkgs.distrobox ];
    text = ''
      ${boiteKali}
      boite_creer
      # La boîte voit le système hôte sous /run/host
      dans_boite bash "/run/host${claudeDansKali}"
      exporter claude-desktop
      echo "✔ Claude Desktop installé : menu → Claude. Mises à jour : maj (ou apt upgrade)."
    '';
  };
in
{
  environment.systemPackages = with pkgs; [
    aptComplet
    kali
    installerClaude
    distrobox # boîtes Linux (Kali, Debian, Ubuntu…) avec leur propre gestionnaire de paquets
    (makeDesktopItem {
      name = "installer-claude-desktop";
      desktopName = "Installer Claude Desktop";
      exec = "installer-claude-desktop";
      icon = "system-software-install";
      terminal = true;
      categories = [ "Utility" ];
    })

    # ── Commandes de base, comme sur Kali / Debian ─────────────────
    vim # vi, vim, xxd
    net-tools # ifconfig, netstat, route, arp
    wirelesstools # iwconfig
    iw
    psmisc # killall, pstree, fuser
    procps # ps, top, free, watch, pkill
    zip
    unrar
    zstd
    rsync
    screen
    bc
    pv
    dos2unix
    xclip # presse-papiers en ligne de commande
    xsel
    tealdeer # tldr : exemples d'utilisation d'une commande
    man-pages # pages de manuel Linux (man 2 / man 3)
    man-pages-posix
    lsb-release
    lshw # matériel
    dmidecode
    inxi
    hwinfo
    sysstat # iostat, sar, mpstat
    iotop
    btop
    strace
    ltrace
    openssl
    gnupg
    # Disques : partitions, NTFS (le disque Windows), exFAT (clés USB), partages réseau
    parted
    gptfdisk # gdisk
    gparted
    ntfs3g
    exfatprogs
    dosfstools
    cifs-utils
    nfs-utils
    smartmontools # smartctl : santé des disques
  ];

  # Commandes ajoutées par la boîte Kali (distrobox-export --bin)
  environment.localBinInPath = true;
}
