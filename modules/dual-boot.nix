# Double démarrage avec Windows installé sur un AUTRE disque.
# Le menu de démarrage de NixOS ne voit que son propre disque : Windows n'y
# apparaît pas. Pour y aller :
#   - `reboot-windows` (ou Menu → « Redémarrer sous Windows ») : redémarre une
#     seule fois sur Windows, puis NixOS redevient le choix par défaut ;
#   - ou le menu de démarrage du BIOS (F12, F11 ou F8 selon la carte mère).
{ pkgs, ... }:
let
  rebootWindows = pkgs.writeShellApplication {
    name = "reboot-windows";
    runtimeInputs = [
      pkgs.efibootmgr
      pkgs.gawk
    ];
    text = ''
      n="$(efibootmgr | awk '/Windows Boot Manager/ { sub(/^Boot/, "", $1); sub(/\*$/, "", $1); print $1; exit }')"
      if [ -z "$n" ]; then
        echo "✘ Aucune entrée « Windows Boot Manager » dans le BIOS." >&2
        exit 1
      fi
      sudo efibootmgr --bootnext "$n" >/dev/null
      echo "→ Redémarrage sous Windows"
      systemctl reboot
    '';
  };
in
{
  environment.systemPackages = [
    pkgs.efibootmgr # entrées de démarrage du BIOS : `sudo efibootmgr`
    rebootWindows
    (pkgs.makeDesktopItem {
      name = "reboot-windows";
      desktopName = "Redémarrer sous Windows";
      exec = "reboot-windows";
      icon = "system-reboot";
      terminal = true; # pour le mot de passe sudo
      categories = [ "System" ];
    })
  ];
}
