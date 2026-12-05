# Double démarrage avec Windows installé sur un AUTRE disque.
# Le menu de démarrage de NixOS (systemd-boot) ne voit que sa propre partition
# EFI. À chaque démarrage, `windows-boot-sync` y recopie le dossier
# EFI/Microsoft de la partition EFI de Windows : « Windows Boot Manager »
# apparaît alors dans le menu (à partir du démarrage suivant), et il reste à
# jour après les mises à jour de Windows. Le chargeur de Windows est signé par
# Microsoft : il démarre aussi avec le Secure Boot (clés Microsoft gardées).
# Autres façons d'aller sur Windows :
#   - `reboot-windows` (ou Menu → « Redémarrer sous Windows ») : redémarre une
#     seule fois sur Windows, puis NixOS redevient le choix par défaut ;
#   - le menu de démarrage du BIOS (F11 sur MSI, F8 sur ASUS, F12 ailleurs).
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
  systemd.services.windows-boot-sync = {
    description = "Copie du démarrage de Windows dans le menu de NixOS";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    path = with pkgs; [
      util-linux
      rsync
      coreutils
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      ESP=c12a7328-f81f-11d2-ba4b-00a0c93ec93b # type GPT « partition système EFI »
      boot="$(readlink -f "$(findmnt -no SOURCE /boot)")"
      m="$(mktemp -d)"
      trap 'umount -q "$m" 2>/dev/null || true; rmdir "$m"' EXIT
      lsblk -nrpo NAME,PARTTYPE | while read -r dev type; do
        [ "$type" = "$ESP" ] && [ "$(readlink -f "$dev")" != "$boot" ] || continue
        mount -o ro "$dev" "$m" 2>/dev/null || continue
        if [ -f "$m/EFI/Microsoft/Boot/bootmgfw.efi" ]; then
          mkdir -p /boot/EFI/Microsoft
          rsync -rt --delete --modify-window=2 "$m/EFI/Microsoft/" /boot/EFI/Microsoft/
          echo "Démarrage de Windows copié depuis $dev"
        fi
        umount "$m"
      done
    '';
  };

  # Partitions Windows (NTFS) lisibles depuis NixOS, en LECTURE SEULE (aucun
  # risque pour Windows) : le disque système dans /mnt/windows, les autres dans
  # /mnt/windows-<nom>. Sert aussi à fond-anime (Wallpaper Engine de Windows).
  systemd.services.windows-montage = {
    description = "Partitions Windows en lecture seule dans /mnt";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    path = with pkgs; [
      util-linux
      ntfs3g
      coreutils
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      # Montage direct à l'emplacement final : un « mount --move » depuis /tmp
      # échoue sous systemd (montages partagés)
      monter() { mount -t ntfs3 -o ro,umask=022 "$1" "$2" 2>/dev/null || ntfs-3g -o ro,umask=022 "$1" "$2"; }
      lsblk -nrpo NAME,FSTYPE,MOUNTPOINT | while read -r dev fs mp; do
        [ "$fs" = ntfs ] || continue
        # Reste de l'ancienne version (montage temporaire resté dans /tmp)
        case "$mp" in /tmp/tmp.*) umount "$mp" && rmdir "$mp" && mp="" ;; esac
        [ -z "$mp" ] || continue
        cible="/mnt/windows-$(basename "$dev")"
        mkdir -p "$cible"
        if ! monter "$dev" "$cible"; then rmdir "$cible"; continue; fi
        # Le disque système de Windows : aussi accessible sous /mnt/windows
        if [ -d "$cible/Windows/System32" ] && ! mountpoint -q /mnt/windows; then
          umount "$cible" && rmdir "$cible"
          cible=/mnt/windows
          mkdir -p "$cible"
          monter "$dev" "$cible" || { rmdir "$cible"; continue; }
        fi
        echo "$dev → $cible (lecture seule)"
      done
    '';
  };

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
