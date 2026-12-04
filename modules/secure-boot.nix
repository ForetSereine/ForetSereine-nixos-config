# Secure Boot avec lanzaboote (https://github.com/nix-community/lanzaboote).
# Remplace systemd-boot par sa version signée : le noyau et l'initrd sont signés
# avec TES propres clés, générées sur la machine (jamais dans ce dépôt).
#
# Déroulement, entièrement automatique :
#   1. Installation normale (Secure Boot désactivé ou en « Setup Mode »).
#   2. Premier démarrage : les clés sont créées dans /var/lib/sbctl, puis
#      préparées pour le BIOS (avec les clés Microsoft, pour garder le
#      démarrage des cartes et du matériel signé par Microsoft).
#   3. Redémarrage : si le BIOS est en « Setup Mode », systemd-boot y enregistre
#      les clés et le Secure Boot devient actif.
#
# BIOS en Setup Mode (ThinkPad : Security → Secure Boot → « Reset to Setup Mode »
# ou « Clear All Secure Boot Keys », puis Secure Boot sur On). Tant que ce n'est
# pas fait, la machine démarre normalement sans Secure Boot.
# Vérifier : `sudo sbctl status` / `bootctl status`. Guide : README, « Secure Boot ».
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.machine.secureBoot;
in
{
  options.machine.secureBoot.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Démarrage signé (Secure Boot) avec lanzaboote et des clés propres à la machine.";
  };

  config = lib.mkIf cfg.enable {
    # lanzaboote remplace le module systemd-boot (même menu, mêmes générations)
    boot.loader.systemd-boot.enable = lib.mkForce false;
    # Pas d'édition de la ligne de commande du noyau au menu de démarrage :
    # sinon `init=/bin/sh` suffirait à contourner le Secure Boot
    boot.loader.systemd-boot.editor = false;

    boot.lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl"; # clés privées : root uniquement, sur la machine
      # configurationLimit : repris de systemd-boot (common.nix, 5 générations)

      # Clés créées au premier démarrage (installation non signée la 1re fois)
      autoGenerateKeys.enable = true;
      autoEnrollKeys = {
        enable = true;
        # Clés Microsoft gardées : sans elles, certains BIOS / cartes (graphique,
        # réseau) refusent de démarrer. Ne pas changer sans savoir ce qu'on fait.
        includeMicrosoftKeys = true;
        # Pas de redémarrage surprise pendant un rebuild : on redémarre soi-même
        autoReboot = false;
      };
    };

    # sbctl : état du Secure Boot, vérification des signatures (`sudo sbctl status`)
    environment.systemPackages = [ pkgs.sbctl ];
  };
}
