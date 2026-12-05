# Animation de démarrage (Plymouth, pkgs/link-start-plymouth) : de la fin du
# BIOS jusqu'à l'écran de connexion, qui reprend le même tunnel bleu (fond et
# thème « Link-Start »). À l'arrêt / redémarrage : « DÉCONNEXION ».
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
    inherit (cfg) phrase;
  };
  fondConnexion = "${linkStart}/share/backgrounds/link-start/connexion.png";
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
    dureeMin = lib.mkOption {
      type = lib.types.int;
      default = 10;
      description = ''
        Secondes depuis le démarrage du noyau avant l'écran de connexion :
        laisse l'animation (≈ 6 s) se terminer sur un PC rapide. 0 = pas d'attente.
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

    # ── Arrêt / redémarrage : laisser le temps à « DÉCONNEXION » (≈ 3 s) ──
    systemd.services.link-start-deconnexion = {
      description = "Animation de déconnexion";
      unitConfig.DefaultDependencies = false;
      wantedBy = [
        "poweroff.target"
        "reboot.target"
        "halt.target"
      ];
      after = [
        "plymouth-poweroff.service"
        "plymouth-reboot.service"
        "plymouth-halt.service"
      ];
      before = [
        "systemd-poweroff.service"
        "systemd-reboot.service"
        "systemd-halt.service"
        "final.target"
      ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.coreutils}/bin/sleep 3.3";
      };
    };
  };
}
