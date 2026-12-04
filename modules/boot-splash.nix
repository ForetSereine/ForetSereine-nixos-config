# Animation de démarrage (Plymouth, pkgs/link-start-plymouth) : de la fin du
# BIOS jusqu'à l'écran de connexion. Aussi à l'arrêt (« DÉCONNEXION »).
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
  };

  config = lib.mkIf cfg.enable {
    boot.plymouth = {
      enable = true;
      theme = "link-start";
      themePackages = [
        (pkgs.callPackage ../pkgs/link-start-plymouth/package.nix {
          inherit username hostname;
          inherit (cfg) phrase;
        })
      ];
      # Police à chasse fixe : les lignes « Toucher …… OK » restent alignées
      font = "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSansMono.ttf";
    };
    # Plymouth dès le début (initrd systemd), sans texte de démarrage par-dessus
    boot.initrd.systemd.enable = true;
    boot.initrd.verbose = false;
    boot.consoleLogLevel = 3;
    boot.kernelParams = [
      "quiet"
      "splash"
      "udev.log_level=3"
      "systemd.show_status=auto"
    ];
  };
}
