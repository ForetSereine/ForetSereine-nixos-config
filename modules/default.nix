# Socle du système. Chaque fichier se désactive en commentant sa ligne.
{
  imports = [
    ./common.nix # nix, boot, langue, comptes, allègement
    ./linux-base.nix # commandes de base, `apt` façon NixOS, boîte Kali, Claude Desktop
    ./secure-boot.nix # démarrage signé (lanzaboote), activé dans hosts/machine
    ./boot-splash.nix # animation de démarrage « Link Start » (Plymouth)
    ./fond-anime.nix # fond d'écran animé (tunnel, vidéos, Wallpaper Engine) + Steam
    ./auto-upgrade.nix # mise à jour hebdomadaire
    ./disk.nix # disque système (choisi à l'installation), btrfs compressé
    ./dual-boot.nix # Windows sur un autre disque : dans le menu de démarrage
    ./network.nix # DHCP + DNS Cloudflare
    ./desktop.nix # son, Bluetooth, pilote graphique intégré, polices
    ./nvidia.nix # pilote NVIDIA si settings.nix le demande
    ./xfce.nix # bureau XFCE façon Kali
    ./virtualisation.nix # Docker, démarré à la demande
    ./security.nix # pare-feu
    ./apps.nix # applications du quotidien
    ./software-center.nix # logithèque : installer des applis en un clic (Flathub)
    ./network-tools.nix
    ./dev.nix
    ./pentest.nix
    ./kali-tools.nix # tous les outils de Kali présents dans nixpkgs
    ./dfir.nix
    ./home.nix
  ];
}
