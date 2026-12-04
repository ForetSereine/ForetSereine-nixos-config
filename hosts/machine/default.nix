# La machine. Ce qui change d'un PC à l'autre (disque, carte NVIDIA) est dans
# settings.nix, rempli par scripts/install.sh, qui régénère aussi
# hardware-configuration.nix sur la machine.
{ hostname, ... }:
let
  settings = import ../../settings.nix;
in
{
  imports = [
    ../../modules
    ./hardware-configuration.nix
  ];

  networking.hostName = hostname;

  # ⚠ Ce disque est EFFACÉ EN ENTIER à l'installation (choisi par install.sh).
  machine.disk.device = settings.disk or "/dev/nvme0n1";

  # Carte NVIDIA (modules/nvidia.nix) : détectée par install.sh
  machine.nvidia = {
    carte = settings.nvidia or "aucune";
    prime = settings.prime or null;
  };

  # Profils d'énergie (économie / équilibré / performance). Sur un portable :
  # `powerprofilesctl set power-saver` pour allonger l'autonomie.
  services.power-profiles-daemon.enable = true;

  # Secure Boot (modules/secure-boot.nix) : clés générées au premier démarrage,
  # enregistrées dans le BIOS au redémarrage suivant s'il est en « Setup Mode ».
  machine.secureBoot.enable = true;

  # Tous les outils de Kali (~12 Go). Mettre false pour un système plus léger.
  machine.kaliTools.enable = true;

  # Version de NixOS à l'INSTALLATION. Ne jamais la changer ensuite.
  system.stateVersion = "26.05";
}
