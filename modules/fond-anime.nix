# Fond d'écran animé, façon Wallpaper Engine.
#   - par défaut : le fond Wallpaper Engine « Kirito x Asuna / Sword Art Online »
#     (Workshop 3463520581) sur tous les écrans, sinon le tunnel bleu en boucle ;
#   - n'importe quelle vidéo ou GIF, en boucle (mpv) ;
#   - les fonds Wallpaper Engine (Steam) avec linux-wallpaperengine.
# Menu → « Fond d'écran animé » pour choisir, ou en ligne de commande :
#   fond-anime                 relancer le fond choisi
#   fond-anime ~/Vidéos/x.mp4  une vidéo ou un GIF
#   fond-anime tunnel          le tunnel bleu (par défaut)
#   fond-anime we 1234567890   un fond Wallpaper Engine (identifiant Steam Workshop)
#   fond-anime off             fond d'écran fixe (Paramètres du bureau)
# Le choix est gardé (~/.config/fond-anime/choix) et relancé à chaque session.
# Pendant un fond animé, le bureau XFCE (icônes, clic droit) est mis en pause.
#
# Wallpaper Engine : appli payante de Steam (Windows). Les fonds et ressources
# sont cherchés dans le Steam de NixOS ET dans celui de Windows (disque Windows
# lu en lecture seule, /mnt/windows) : rien à réinstaller si Wallpaper Engine
# est déjà sur Windows. Sinon, dans le Steam de NixOS : activer Steam Play
# (Proton), installer Wallpaper Engine, s'abonner aux fonds dans le Workshop.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.machine.fondAnime;
  tunnel = "${config.machine.bootSplash.paquet}/share/link-start/fond-tunnel.mp4";
  fenetreBureau = pkgs.callPackage ../pkgs/fenetre-bureau/package.nix { };

  fondAnime = pkgs.writeShellApplication {
    name = "fond-anime";
    runtimeInputs = with pkgs; [
      fenetreBureau
      mpv
      xrandr
      xfdesktop
      linux-wallpaperengine
      zenity
      libnotify # notify-send
      procps
      util-linux # setsid
      gawk
      coreutils
    ];
    text = ''
      etat="''${XDG_CONFIG_HOME:-$HOME/.config}/fond-anime"
      mkdir -p "$etat"
      choix_fichier="$etat/choix"
      journal="$etat/journal.txt"

      usage() {
        echo "fond-anime [tunnel | <vidéo ou GIF> | we <identifiant ou dossier> | off | choisir | diag]"
      }
      ecrans() { # « nom largeurxhauteur+x+y », un écran par ligne
        xrandr --listactivemonitors | awk 'NR > 1 { split($3, g, "[/x+]"); print $4, g[1] "x" g[3] "+" g[5] "+" g[6] }'
      }
      arreter() {
        pkill -f -- '--title=fond-anime' 2>/dev/null || true
        pkill -f '[/ ]fenetre-bureau |^fenetre-bureau ' 2>/dev/null || true
        pkill -f '[/ ]icones-bureau |^icones-bureau ' 2>/dev/null || true
        pkill -x xwinwrap 2>/dev/null || true # anciennes versions
        pkill -f '[/ ]linux-wallpaperengine |^linux-wallpaperengine ' 2>/dev/null || true
      }
      sans_bureau() { xfdesktop --quit >/dev/null 2>&1 || true; }
      # Icônes du bureau (Dossier personnel, Corbeille, ~/Bureau…) par-dessus le
      # fond animé, sur l'écran principal : xfdesktop, arrêté, ne les montre plus
      icones() {
        geo=$(xrandr --listactivemonitors | awk 'NR > 1 && $2 ~ /\*/ { split($3, g, "[/x+]"); print g[1] "x" g[3] "+" g[5] "+" g[6]; exit }')
        [ -n "$geo" ] || geo=$(ecrans | awk 'NR == 1 { print $2 }')
        IFS='x+' read -r l h x y <<<"$geo"
        sleep 1 # après les fenêtres du fond, pour être au-dessus
        setsid -f icones-bureau "$x" "$y" "$l" "$h" >>"$journal" 2>&1
      }
      avec_bureau() { pgrep -x xfdesktop >/dev/null || setsid -f xfdesktop >/dev/null 2>&1; }

      # Une vidéo / un GIF en boucle sur chaque écran, dans une fenêtre de type
      # « bureau » : toujours sous la barre des tâches et toutes les fenêtres
      video() {
        arreter
        sans_bureau
        while read -r _ geo; do
          IFS='x+' read -r l h x y <<<"$geo"
          setsid -f fenetre-bureau "$x" "$y" "$l" "$h" -- \
            mpv -wid WID --title=fond-anime --loop=inf --no-audio --hwdec=auto \
            --panscan=1.0 --no-osc --no-osd-bar --no-input-default-bindings \
            --really-quiet "$1" >>"$journal" 2>&1
        done < <(ecrans)
        icones
      }

      # Dossiers steamapps : Steam de NixOS, et Steam de Windows (disque Windows
      # monté en lecture seule dans /mnt/windows*, voir dual-boot.nix)
      steamapps() {
        for r in "$HOME/.local/share/Steam/steamapps" "$HOME/.steam/steam/steamapps" \
          /mnt/windows*/"Program Files (x86)"/Steam/steamapps \
          /mnt/windows*/Steam/steamapps /mnt/windows*/SteamLibrary/steamapps; do
          if [ -d "$r" ]; then echo "$r"; fi
        done
      }

      wallpaper_engine() {
        arreter
        sans_bureau
        fond="$1"
        options=()
        while read -r r; do
          # Fond du Workshop (identifiant) → son dossier ; ressources du moteur
          if [ ! -d "$fond" ] && [ -d "$r/workshop/content/431960/$1" ]; then fond="$r/workshop/content/431960/$1"; fi
          if [ ''${#options[@]} -eq 0 ] && [ -d "$r/common/wallpaper_engine/assets" ]; then
            options=(--assets-dir "$r/common/wallpaper_engine/assets")
          fi
        done < <(steamapps)
        while read -r nom _; do options+=(--screen-root "$nom"); done < <(ecrans) # tous les écrans
        setsid -f linux-wallpaperengine "''${options[@]}" --silent --scaling fill "$fond" >"$journal" 2>&1
        icones
        sleep 4
        if ! pgrep -f '[/ ]linux-wallpaperengine |^linux-wallpaperengine ' >/dev/null; then
          echo "✘ Wallpaper Engine n'a pas démarré (Wallpaper Engine installé dans Steam ? identifiant ?)" >&2
          tail -n 5 "$journal" >&2
          echo "  → retour au tunnel. Détails : fond-anime diag" >&2
          notify-send -i preferences-desktop-wallpaper "Fond Wallpaper Engine introuvable" \
            "Le tunnel bleu le remplace. Pour savoir pourquoi : fond-anime diag" 2>/dev/null || true
          video ${tunnel}
          return 1
        fi
      }

      diag() { # ce que fond-anime trouve, pour comprendre un fond qui ne s'affiche pas
        echo "Choix : $(cat "$choix_fichier" 2>/dev/null || echo "(par défaut) "${lib.escapeShellArg cfg.parDefaut})"
        echo "Écrans :"; ecrans | sed 's/^/  /'
        echo "Disques Windows (lecture seule) :"
        found=0
        for m in /mnt/windows*; do
          if mountpoint -q "$m"; then echo "  ✔ $m"; found=1; fi
        done
        [ "$found" = 1 ] || echo "  ✘ aucun (systemctl status windows-montage)"
        echo "Dossiers Steam :"
        steamapps | while read -r r; do
          echo "  ✔ $r"
          if [ -d "$r/common/wallpaper_engine/assets" ]; then echo "      ✔ Wallpaper Engine (assets)"; else echo "      ✘ pas de Wallpaper Engine ici"; fi
          n=$(find "$r/workshop/content/431960" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l)
          echo "      fonds du Workshop : $n"
          if [ -d "$r/workshop/content/431960/3463520581" ]; then echo "      ✔ Kirito x Asuna (3463520581)"; fi
        done
        [ -n "$(steamapps)" ] || echo "  ✘ aucun"
        echo "Dernier journal ($journal) :"
        tail -n 15 "$journal" 2>/dev/null | sed 's/^/  /'
      }

      demarrer() {
        choix=$(cat "$choix_fichier" 2>/dev/null || echo ${lib.escapeShellArg cfg.parDefaut})
        case "$choix" in
          off) arreter; avec_bureau ;;
          we:*) wallpaper_engine "''${choix#we:}" ;;
          tunnel | "") video ${tunnel} ;;
          *) video "$choix" ;;
        esac
      }

      choisir() { # fenêtre de choix (menu « Fond d'écran animé »)
        r=$(zenity --list --title="Fond d'écran animé" --width=460 --height=300 \
          --column=Choix "Tunnel bleu (par défaut)" "Une vidéo ou un GIF…" \
          "Wallpaper Engine (Steam)…" "Wallpaper Engine (dossier)…" \
          "Fond fixe (arrêter l'animation)") || exit 0
        case "$r" in
          Tunnel*) echo tunnel >"$choix_fichier"; demarrer ;;
          Une*)
            f=$(zenity --file-selection --title="Vidéo ou GIF" \
              --file-filter="Vidéos et GIF | *.mp4 *.webm *.mkv *.mov *.avi *.gif") || exit 0
            readlink -f "$f" >"$choix_fichier"; demarrer ;;
          "Wallpaper Engine (dossier)…")
            f=$(zenity --file-selection --directory \
              --title="Dossier du fond Wallpaper Engine (avec project.json)") || exit 0
            echo "we:$f" >"$choix_fichier"
            demarrer || zenity --error --text="Wallpaper Engine n'a pas démarré : voir ~/.config/fond-anime/journal.txt"
            ;;
          Wallpaper*)
            id=$(zenity --entry --title="Wallpaper Engine" \
              --text="Identifiant du fond (Steam Workshop : le nombre dans l'adresse)") || exit 0
            echo "we:$id" >"$choix_fichier"
            demarrer || zenity --error --text="Wallpaper Engine n'a pas démarré : est-il installé dans Steam ?"
            ;;
          Fond*) echo off >"$choix_fichier"; arreter; avec_bureau ;;
        esac
      }

      case "''${1:-on}" in
        on | demarrer) demarrer ;;
        session) sleep 3; demarrer ;; # ouverture de session : après le bureau XFCE
        choisir) choisir ;;
        diag) diag ;;
        tunnel) echo tunnel >"$choix_fichier"; demarrer ;;
        off)
          echo off >"$choix_fichier"
          arreter
          avec_bureau
          echo "Fond animé arrêté : fond fixe (Paramètres du bureau)."
          ;;
        we)
          [ -n "''${2:-}" ] || { echo "Usage : fond-anime we <identifiant ou dossier>" >&2; exit 1; }
          echo "we:$2" >"$choix_fichier"
          demarrer
          ;;
        -h | --help | aide) usage ;;
        *)
          [ -e "$1" ] || { echo "✘ Fichier introuvable : $1" >&2; usage; exit 1; }
          readlink -f "$1" >"$choix_fichier"
          demarrer
          ;;
      esac
    '';
  };
in
{
  options.machine.fondAnime = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Fond d'écran animé (fond-anime), Steam et linux-wallpaperengine.";
    };
    parDefaut = lib.mkOption {
      type = lib.types.str;
      # Kirito x Asuna / Sword Art Online [4K] (Workshop 3463520581) ; s'il
      # n'est pas trouvé (Wallpaper Engine absent), le tunnel bleu le remplace
      default = "we:3463520581";
      example = "tunnel";
      description = ''
        Fond tant que rien n'a été choisi : "tunnel", "off" (fond fixe), un
        chemin de vidéo/GIF, ou "we:<identifiant>" (Wallpaper Engine).
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      fondAnime
      pkgs.linux-wallpaperengine
      (pkgs.makeDesktopItem {
        name = "fond-anime";
        desktopName = "Fond d'écran animé";
        genericName = "Wallpaper Engine";
        exec = "fond-anime choisir";
        icon = "preferences-desktop-wallpaper";
        categories = [
          "Settings"
          "DesktopSettings"
        ];
      })
    ];
    # Relancé à chaque ouverture de session
    environment.etc."xdg/autostart/fond-anime.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=Fond d'écran animé
      Exec=${fondAnime}/bin/fond-anime session
      NoDisplay=true
    '';
    # Steam : pour Wallpaper Engine (et les jeux)
    programs.steam.enable = true;
  };
}
