# Animation de démarrage (Plymouth, pkgs/link-start-plymouth) : de la fin du
# BIOS jusqu'à l'écran de connexion, qui reprend le même tunnel bleu (fond et
# thème « Link-Start »). À l'arrêt / redémarrage : vidéo « DÉCONNEXION », jouée
# dans la session juste avant que l'affichage s'arrête (link-start-deconnexion).
# Désactiver : machine.bootSplash.enable = false; dans hosts/machine/default.nix
# Tester sans redémarrer : sudo plymouthd; sudo plymouth show-splash; sleep 8; sudo plymouth quit
{
  config,
  lib,
  pkgs,
  username,
  hostname,
  ...
}:
let
  cfg = config.machine.bootSplash;
  linkStart = pkgs.callPackage ../pkgs/link-start-plymouth/package.nix {
    inherit username hostname;
    inherit (cfg) phrase monde;
  };
  fondConnexion = "${linkStart}/share/backgrounds/link-start/connexion.png";

  # Lancé à l'ouverture de session. Prend un verrou « delay » de logind : à
  # l'arrêt ou au redémarrage, l'arrêt attend (8 s au plus) que la vidéo de
  # déconnexion soit jouée en plein écran, pendant que l'affichage marche encore.
  deconnexion = pkgs.writeShellApplication {
    name = "link-start-deconnexion";
    runtimeInputs = with pkgs; [
      systemd # systemd-inhibit, busctl
      glib # gdbus
      mpv
      gnugrep
    ];
    text = ''
      if [ "''${1:-}" != --verrou ]; then
        exec systemd-inhibit --what=shutdown --mode=delay --who="Link Start" \
          --why="Animation de déconnexion" -- "$0" --verrou
      fi
      while read -r ligne; do
        case "$ligne" in
          *PrepareForShutdown*true*)
            video=${linkStart}/share/link-start/au-revoir.mp4
            if busctl get-property org.freedesktop.login1 /org/freedesktop/login1 \
              org.freedesktop.login1.Manager PreparingForShutdownWithMetadata 2>/dev/null |
              grep -qE 'reboot|kexec'; then
              video=${linkStart}/share/link-start/redemarrage.mp4
            fi
            mpv --fs --ontop --no-border --no-osc --no-osd-bar --no-input-default-bindings \
              --no-audio --really-quiet --keep-open=no "$video" || true
            exit 0 # libère le verrou : l'arrêt continue
            ;;
        esac
      done < <(gdbus monitor --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1)
    '';
  };
in
{
  options.machine.bootSplash = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Animation de démarrage « Link Start ».";
    };
    phrase = lib.mkOption {
      type = lib.types.str;
      default = "LINK START";
      description = "Phrase affichée au début de l'animation.";
    };
    monde = lib.mkOption {
      type = lib.types.str;
      default = "NixOS";
      description = "Nom du monde dans « Bienvenue dans <monde> ! ».";
    };
    paquet = lib.mkOption {
      type = lib.types.package;
      internal = true;
      readOnly = true;
      default = linkStart;
      description = "Paquet Link Start (animation, écran de connexion, vidéos), pour les autres modules.";
    };
    dureeMin = lib.mkOption {
      type = lib.types.int;
      default = 23;
      description = ''
        Secondes depuis le démarrage du noyau avant l'écran de connexion :
        laisse l'animation (≈ 19 s, comme la scène) se terminer. 0 = pas d'attente.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    boot.plymouth = {
      enable = true;
      theme = "link-start";
      themePackages = [ linkStart ];
      # Police à chasse fixe : les lignes « Toucher …… OK » restent alignées
      font = "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSansMono.ttf";
    };
    # Sans texte de démarrage par-dessus l'animation
    boot.consoleLogLevel = 3;
    boot.kernelParams = [
      "quiet"
      "splash"
      "udev.log_level=3"
      "systemd.show_status=auto"
    ]
    # Sans NVIDIA sur l'écran (puce intégrée, portable Optimus) : utiliser tout de
    # suite l'écran du BIOS (simpledrm) au lieu d'attendre 8 s le pilote graphique.
    # Avec une NVIDIA sur l'écran, son pilote est chargé dès le début (nvidia.nix).
    ++ lib.optional (
      config.machine.nvidia.carte == "aucune" || config.machine.nvidia.prime != null
    ) "plymouth.use-simpledrm";

    # L'écran de connexion attend la fin de l'animation (PC rapide)
    systemd.services.link-start-attente = lib.mkIf (cfg.dureeMin > 0) {
      description = "Laisser l'animation de démarrage se terminer";
      wantedBy = [ "display-manager.service" ];
      before = [ "display-manager.service" ];
      serviceConfig.Type = "oneshot";
      script = ''
        while [ "$(cut -d. -f1 /proc/uptime)" -lt ${toString cfg.dureeMin} ]; do sleep 0.2; done
      '';
    };

    # ── Écran de connexion assorti (au lieu de l'écran noir de la fin) ──
    # Dès que l'affichage démarre, le tunnel est posé en fond d'écran (avant
    # même l'écran de connexion), puis l'écran de connexion s'affiche dessus.
    services.xserver.displayManager.setupCommands = ''
      ${pkgs.hsetroot}/bin/hsetroot -cover ${fondConnexion} || true
    '';
    services.xserver.displayManager.lightdm = {
      background = lib.mkForce fondConnexion;
      greeters.gtk = {
        theme = lib.mkForce {
          name = "Link-Start"; # Kali-Dark + cadre bleu translucide, bord cyan
          package = linkStart;
        };
        extraConfig = ''
          user-background = false
        '';
      };
    };

    # ── Pas d'écran noir entre l'animation et l'écran de connexion ──
    # Comme sous Debian/Kali : c'est LightDM qui arrête l'animation, au moment où
    # il prend l'écran. Sans ça, plymouth-quit l'arrête dès la fin du démarrage
    # des services, bien avant l'écran de connexion → écran noir entre les deux.
    # plymouth-quit ne fait donc rien quand LightDM tourne ou va démarrer (il
    # ne sert que si LightDM échoue). Surtout PAS de « conflicts » entre les
    # deux : à chaque mise à jour, le démarrage de plymouth-quit arrêtait alors
    # LightDM → écran noir, session fermée, et `maj` tué avant d'avoir écrit
    # la nouvelle génération dans le menu de démarrage.
    systemd.services.display-manager.after = [ "plymouth-quit.service" ];
    systemd.services.plymouth-quit.serviceConfig.ExecStart = [
      "" # remplace la commande d'origine (plymouth quit)
      (pkgs.writeShellScript "plymouth-quit-sauf-lightdm" ''
        if ${config.systemd.package}/bin/systemctl -q is-active display-manager.service ||
          ${config.systemd.package}/bin/systemctl list-jobs --no-legend display-manager.service |
          ${pkgs.gnugrep}/bin/grep -q .; then
          exit 0 # LightDM arrête l'animation lui-même
        fi
        exec ${config.boot.plymouth.package}/bin/plymouth quit
      '')
    ];

    # ── Arrêt / redémarrage : vidéo « DÉCONNEXION » dans la session ──
    environment.etc."xdg/autostart/link-start-deconnexion.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=Link Start (déconnexion)
      Exec=${deconnexion}/bin/link-start-deconnexion
      NoDisplay=true
    '';
    # Temps maximal accordé à la vidéo avant l'arrêt (3,75 s + lancement)
    services.logind.settings.Login.InhibitDelayMaxSec = 8;
  };
}
