# Applications graphiques du quotidien : le strict nécessaire.
# Pour en ajouter une : chercher son nom sur https://search.nixos.org/packages,
# l'ajouter à la liste, puis `rebuild`.
{ pkgs, ... }:
{
  programs.firefox.enable = true;

  environment.systemPackages = with pkgs; [
    # Navigateurs, messagerie, musique, code
    google-chrome
    tor-browser # navigation anonyme (réseau Tor)
    discord
    spotify
    vscode
    vlc
    # Snapchat n'existe pas en application Linux : version web, en fenêtre d'application
    (makeDesktopItem {
      name = "snapchat";
      desktopName = "Snapchat";
      genericName = "Messagerie";
      exec = "google-chrome-stable --app=https://web.snapchat.com";
      icon = "internet-chat";
      categories = [
        "Network"
        "InstantMessaging"
      ];
    })
    # Claude Desktop : pas dans NixOS → commande installer-claude-desktop (linux-base.nix)

    mpv # vidéo / audio
    atril # PDF
    remmina # bureau à distance (RDP / VNC)

    # Espace disque
    gdu
    ncdu

    # Infos système (alias neofetch)
    fastfetch
  ];
}
