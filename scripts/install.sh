#!/usr/bin/env bash
# Installation depuis l'ISO NixOS (26.05 ou plus récente) (live, minimal ou graphique), démarrée en UEFI.
# Depuis une copie du dépôt (clé USB, ou `git clone` de TON dépôt) :
#   sudo bash scripts/install.sh
#
# Demande le nom d'utilisateur, le nom de la machine et le disque, détecte la
# carte NVIDIA (le tout écrit dans settings.nix), puis les mots de passe de
# l'utilisateur et de root.
# ⚠ EFFACE EN ENTIER le disque choisi. Les disques contenant Windows sont
#   signalés ; les autres disques ne sont pas touchés.
# Relançable : si le disque est déjà monté sur /mnt (installation interrompue),
# propose de reprendre sans reformater.
set -euo pipefail
# Facultatif : URL de ton propre dépôt Git, pour lancer ce script seul (sans clone)
REPO_URL="${REPO_URL:-}"
export NIX_CONFIG="experimental-features = nix-command flakes"

# Lancé depuis un clone : on s'en sert ; sinon (curl) : on clone le dépôt
SELF="$(readlink -f "$0" 2>/dev/null || true)"
REPO="$(cd "$(dirname "$SELF")/.." 2>/dev/null && pwd || true)"
if [ ! -f "$REPO/flake.nix" ]; then
  [ -n "$REPO_URL" ] || { echo "✘ Lance ce script depuis une copie du dépôt, ou définis REPO_URL." >&2; exit 1; }
  REPO=/tmp/nixos-config
  if [ -d "$REPO/.git" ]; then
    echo "→ Mise à jour de $REPO"
    nix run nixpkgs#git -- -C "$REPO" pull --ff-only
  else
    echo "→ Clonage de $REPO_URL dans $REPO"
    nix run nixpkgs#git -- clone "$REPO_URL" "$REPO"
  fi
  SELF="$REPO/scripts/install.sh"
fi

# Partitionner et installer exigent root : relance automatique via sudo
[ "$(id -u)" -eq 0 ] || exec sudo bash "$SELF" "$@"

# Secure Boot (modules/secure-boot.nix, lanzaboote) : le 1er démarrage n'est pas
# signé (les clés sont créées sur la machine à ce moment-là). Il faut donc que le
# Secure Boot soit désactivé, ou que le BIOS soit en « Setup Mode » (sans clés) :
# dans ce cas les clés y sont enregistrées automatiquement au 2e démarrage.
efivar() { od -An -t u1 -j4 -N1 /sys/firmware/efi/efivars/"$1"-8be4df61-93ca-11d2-aa0d-00e098032b8c 2>/dev/null | tr -d ' ' || true; }
SB="$(efivar SecureBoot)"
SM="$(efivar SetupMode)"
if [ ! -d /sys/firmware/efi ]; then
  echo "✘ L'ISO n'a pas démarré en mode UEFI : redémarre dessus en UEFI." >&2
  exit 1
elif [ "$SM" = 1 ]; then
  echo "✔ BIOS en Setup Mode : le Secure Boot s'activera tout seul au 2e démarrage."
elif [ "$SB" = 1 ]; then
  echo "⚠ Secure Boot est ACTIF avec les clés du constructeur."
  echo "  Le 1er démarrage de NixOS sera refusé. Avant de redémarrer, dans le BIOS :"
  echo "  désactive le Secure Boot, ou mieux, passe-le en « Setup Mode »"
  echo "  (ThinkPad : Security → Secure Boot → Reset to Setup Mode). Voir README, « Secure Boot »."
  read -rp "  Continuer quand même ? Taper OUI : " ans
  [ "$ans" = "OUI" ] || exit 1
fi

# Nom d'utilisateur et nom de la machine → settings.nix
cur() { sed -n "s/^ *$1 = \"\(.*\)\";.*/\1/p" "$REPO/settings.nix" | head -n1; }
while :; do
  read -rp "Nom d'utilisateur [$(cur username)] : " NEWUSER
  NEWUSER="${NEWUSER:-$(cur username)}"
  if [[ "$NEWUSER" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] && [ "$NEWUSER" != root ]; then break; fi
  echo "  Minuscules, chiffres, - et _, en commençant par une lettre (et pas « root »)."
done
while :; do
  read -rp "Nom de la machine [$(cur hostname)] : " HOST
  HOST="${HOST:-$(cur hostname)}"
  if [[ "$HOST" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]]; then break; fi
  echo "  Lettres, chiffres et - (pas au début ni à la fin), 63 caractères max."
done
echo "✔ $NEWUSER㉿$HOST"

# Disque système : disques internes (la clé USB de l'ISO est exclue).
# Ceux qui contiennent Windows (NTFS / BitLocker) sont signalés.
echo
echo "Disques internes :"
mapfile -t DISKS < <(lsblk -dnpo NAME,TYPE,TRAN | awk '$2 == "disk" && $3 != "usb" && $1 !~ /zram|loop/ { print $1 }')
[ "${#DISKS[@]}" -gt 0 ] || { echo "✘ Aucun disque interne trouvé." >&2; exit 1; }
# Démarrage de Windows (EFI/Microsoft) présent sur une partition FAT du disque ?
# (Windows met parfois son ESP sur l'AUTRE disque : l'effacer le rendrait inbootable)
winboot() {
  local p m r=1
  for p in $(lsblk -nrpo NAME,FSTYPE "$1" | awk '$2 == "vfat" { print $1 }'); do
    m="$(mktemp -d)"
    if mount -o ro "$p" "$m" 2>/dev/null; then
      [ -e "$m/EFI/Microsoft/Boot/bootmgfw.efi" ] && r=0
      umount "$m"
    fi
    rmdir "$m"
  done
  return "$r"
}
DEF=""; LIBRES=0
for i in "${!DISKS[@]}"; do
  d="${DISKS[$i]}"
  fs="$(lsblk -nro FSTYPE "$d" | sort -u | tr '\n' ' ')"
  tag=""
  if grep -qwiE 'ntfs|BitLocker' <<< "$fs"; then tag="  ⚠ WINDOWS"
  elif winboot "$d"; then tag="  ⚠ DÉMARRAGE DE WINDOWS"
  else LIBRES=$((LIBRES+1)); [ -n "$DEF" ] || DEF=$((i+1)); fi
  printf '\n  [%d] %s  %s  %s%s\n' $((i+1)) "$d" "$(lsblk -dno SIZE "$d" | tr -d ' ')" "$(lsblk -dno MODEL "$d")" "$tag"
  lsblk -no NAME,SIZE,FSTYPE,LABEL "$d" | tail -n +2 | sed 's/^/      /'
done
[ "$LIBRES" -eq 1 ] || DEF="" # plusieurs disques possibles : pas de choix par défaut
echo
while :; do
  read -rp "Numéro du disque où installer NixOS (il sera EFFACÉ)${DEF:+ [$DEF]} : " n
  n="${n:-$DEF}"
  if [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le "${#DISKS[@]}" ]; then break; fi
done
DEV="${DISKS[$((n-1))]}"
if grep -qwiE 'ntfs|BitLocker' <<< "$(lsblk -nro FSTYPE "$DEV")" || winboot "$DEV"; then
  echo "⚠ $DEV contient Windows ou son démarrage (EFI/Microsoft) : Windows ne"
  echo "  démarrerait plus. Si c'est bien voulu :"
  read -rp "  Pour l'effacer quand même, taper EFFACER WINDOWS : " ans
  [ "$ans" = "EFFACER WINDOWS" ] || exit 1
fi
# Identifiant stable (/dev/disk/by-id/…) : nvme0n1 / nvme1n1 peuvent s'inverser
DISKID="$DEV"
for pass in 1 2; do
  for l in /dev/disk/by-id/*; do
    case "$l" in *-part*) continue ;; esac
    if [ "$pass" = 1 ]; then case "$l" in *eui.*|*/wwn-*|*_1) continue ;; esac; fi
    if [ "$(readlink -f "$l")" = "$DEV" ]; then DISKID="$l"; break 2; fi
  done
done
echo "✔ Disque système : $DISKID"

# Carte graphique : NVIDIA → pilote selon la génération (identifiant PCI)
NVIDIA=aucune; PRIME=null; NVDEV=""; IGDEV=""; IGKIND=""
for p in /sys/bus/pci/devices/*; do
  case "$(cat "$p/class")" in 0x03*) ;; *) continue ;; esac
  case "$(cat "$p/vendor")" in
    0x10de) NVDEV="${p##*/}"; NVID="$(cat "$p/device")" ;;
    0x8086) IGDEV="${p##*/}"; IGKIND=intel ;;
    0x1002) IGDEV="${p##*/}"; IGKIND=amdgpu ;;
  esac
done
if [ -n "$NVDEV" ]; then
  NAME="$(lspci -s "${NVDEV#0000:}" 2>/dev/null | cut -d: -f3- || true)"
  NAME="${NAME:- NVIDIA [10de:${NVID#0x}]}"
  if [ $((NVID)) -ge $((0x1e00)) ]; then NVIDIA=recente; QUOI="récente (GTX 16xx / RTX) → pilote NVIDIA, modules open"
  elif [ $((NVID)) -ge $((0x1340)) ]; then NVIDIA=ancienne; QUOI="GTX 9xx / 10xx → pilote NVIDIA 580"
  else QUOI="trop ancienne pour le pilote NVIDIA actuel → pilote libre nouveau"; fi
  echo
  echo "Carte NVIDIA :$NAME"
  echo "  Génération $QUOI"
  if [ "$NVIDIA" != aucune ]; then
    read -rp "  Installer le pilote NVIDIA ? [O/n] " r
    [ "${r:-O}" != n ] || NVIDIA=aucune
  fi
  # Portable avec puce intégrée (Optimus) : PRIME, écran sur la puce intégrée
  case "$(cat /sys/class/dmi/id/chassis_type 2>/dev/null || true)" in
    8|9|10|14|31|32) PORTABLE=1 ;; *) PORTABLE=0 ;;
  esac
  if [ "$NVIDIA" != aucune ] && [ "$PORTABLE" = 1 ] && [ -n "$IGDEV" ]; then
    busid() { IFS=':.' read -r _ b d f <<< "$1"; printf 'PCI:%d:%d:%d' $((16#$b)) $((16#$d)) $((16#$f)); }
    PRIME="{ nvidiaBusId = \"$(busid "$NVDEV")\"; ${IGKIND}BusId = \"$(busid "$IGDEV")\"; }"
    echo "  Portable Optimus : PRIME (lancer un jeu sur la NVIDIA : nvidia-offload <programme>)"
  fi
fi

printf '%s\n' \
  "# Ce qui est propre à la machine." \
  "# scripts/install.sh les demande / les détecte et réécrit ce fichier à" \
  "# l'installation ; on peut aussi les changer à la main (puis \`git add settings.nix\`" \
  "# et \`rebuild\`)." \
  "{" \
  "  username = \"$NEWUSER\";" \
  "  hostname = \"$HOST\";" \
  "  # Disque système, EFFACÉ à l'installation" \
  "  disk = \"$DISKID\";" \
  "  # Carte NVIDIA : \"aucune\", \"recente\" (GTX 16xx, RTX…) ou \"ancienne\" (GTX 9xx/10xx)" \
  "  nvidia = \"$NVIDIA\";" \
  "  # Portable Optimus (puce intégrée + NVIDIA) : adresses PCI, sinon null" \
  "  prime = $PRIME;" \
  "}" > "$REPO/settings.nix"

# Régénère la détection du matériel (sans les montages, gérés par disko)
read -rp "Régénérer hosts/machine/hardware-configuration.nix pour cette machine ? [O/n] " r
if [ "${r:-O}" != n ]; then
  nixos-generate-config --no-filesystems --show-hardware-config > "$REPO/hosts/machine/hardware-configuration.nix"
  echo "✔ Matériel détecté"
fi
# Un flake ne voit que les fichiers suivis par Git
if [ -d "$REPO/.git" ]; then nix run nixpkgs#git -- -C "$REPO" add -A; fi

DISK="$(nix eval --raw "$REPO#nixosConfigurations.$HOST.config.machine.disk.device")"
DATA=()
echo "Host : $HOST"
echo "Disque (sera effacé en entier) : $DISK"
echo
for d in "$DISK" "${DATA[@]}"; do
  [ -e "$d" ] || { echo "✘ Disque introuvable : $d (corrige disk dans settings.nix)" >&2; exit 1; }
  lsblk -o NAME,SIZE,MODEL,FSTYPE,MOUNTPOINTS "$d"
done

# Garde-fou : jamais depuis un système installé sur un disque cible
# (seuls des montages sous /mnt, laissés par une installation interrompue, sont admis)
MOUNTS=""
for d in "$DISK" "${DATA[@]}"; do
  m="$(lsblk -nro MOUNTPOINTS "$d" | grep . || true)"
  if echo "$m" | grep -v '^$' | grep -qv '^/mnt'; then
    echo "✘ $d est monté hors de /mnt :" >&2
    echo "$m" >&2
    echo "  Ce script doit tourner depuis l'ISO live (prompt nixos@nixos), pas depuis un système installé." >&2
    exit 1
  fi
  MOUNTS="$MOUNTS$m"
done

FORMAT=1
if mountpoint -q /mnt && [ -n "$MOUNTS" ]; then
  read -rp "Le disque est déjà monté sur /mnt (installation interrompue). Reprendre SANS reformater ? [O/n] " r
  [ "${r:-O}" = "n" ] || FORMAT=0
fi

if [ "$FORMAT" -eq 1 ]; then
  read -rp "Tout effacer sur le disque ci-dessus ? Taper OUI : " ans
  [ "$ans" = "OUI" ] || exit 1
  swapoff /mnt/.swapfile 2>/dev/null || true
  umount -R /mnt 2>/dev/null || true
  # 0. Effacement complet AVANT disko : les anciennes signatures (NTFS de Windows,
  #    ext4…) peuvent survivre sous les nouvelles partitions et faire échouer le
  #    montage (« NTFS signature is missing » sur la partition btrfs).
  for d in "$DISK" "${DATA[@]}"; do
    echo "→ Effacement de $d"
    for p in $(lsblk -nrpo NAME "$d" | tail -n +2); do wipefs -af "$p" >/dev/null || true; done
    wipefs -af "$d" >/dev/null
    blkdiscard -f "$d" 2>/dev/null || dd if=/dev/zero of="$d" bs=1M count=64 status=none
  done
  partprobe 2>/dev/null || true
  rm -f /run/blkid/blkid.tab* # cache blkid périmé
  udevadm settle
  # Sur certaines ISO, `mount` sans -t ne reconnaît pas la partition btrfs et
  # tente NTFS (« NTFS signature is missing ») : or disko monte sans -t. On lui
  # fait essayer btrfs puis vfat en premier (fichier propre à l'ISO, en RAM).
  if ! grep -qx btrfs /etc/filesystems 2>/dev/null; then
    { printf 'btrfs\nvfat\n'; cat /etc/filesystems 2>/dev/null || echo '*'; } > /tmp/filesystems.new
    mv /tmp/filesystems.new /etc/filesystems
  fi
  # 1. Partitionnement + formatage + montage sur /mnt
  nix run github:nix-community/disko/latest -- --mode destroy,format,mount --yes-wipe-all-disks --flake "$REPO#$HOST"
fi

# Sur l'ISO live, / et /tmp sont en RAM : on construit et on swappe sur le disque
# pour ne pas saturer la mémoire (paquets non libres décompressés/construits localement)
mkdir -p /mnt/tmp
chmod 1777 /mnt/tmp
export TMPDIR=/mnt/tmp
if ! swapon --show=NAME --noheadings | grep -qx /mnt/.swapfile; then
  [ -f /mnt/.swapfile ] || btrfs filesystem mkswapfile --size 8g /mnt/.swapfile
  swapon /mnt/.swapfile
fi

# 2. Installation (les mots de passe sont demandés juste après)
#    Parallélisme limité pour ne pas saturer la RAM
nixos-install --flake "$REPO#$HOST" --no-root-passwd --max-jobs 2 --cores 2

# 3. Copie du dépôt dans le home de l'utilisateur
U="$(nix eval --raw "$REPO#nixosConfigurations.$HOST.config.users.users" --apply 'u: builtins.head (builtins.filter (n: u.${n}.isNormalUser) (builtins.attrNames u))')"
mkdir -p "/mnt/home/$U"
rm -rf "/mnt/home/$U/nixos-config"
cp -a "$REPO" "/mnt/home/$U/nixos-config"
nixos-enter --root /mnt -c "chown -R $U:users /home/$U/nixos-config"

# 3b. Mots de passe (absents du dépôt public) : redemandés tant qu'ils ne
#     correspondent pas. Déjà définis (installation reprise) : on peut passer.
for who in "$U" root; do
  if nixos-enter --root /mnt -c "passwd -S $who" 2>/dev/null | awk '{print $2}' | grep -q '^P$'; then
    read -rp "Le mot de passe de $who existe déjà. Le changer ? [o/N] " r
    [ "${r:-N}" = o ] || continue
  fi
  echo "→ Mot de passe de $who"
  until nixos-enter --root /mnt -c "passwd $who"; do echo "  Réessaie."; done
done

# 4. Nettoyage : swap et dossier temporaires
swapoff /mnt/.swapfile && rm -f /mnt/.swapfile
rm -rf /mnt/tmp/*

echo "✔ Installé. Retire l'ISO puis : reboot"
if [ "$(nix eval "$REPO#nixosConfigurations.$HOST.config.machine.secureBoot.enable")" = true ]; then
  echo "  Secure Boot : les clés sont créées au 1er démarrage. Mets le BIOS en Setup Mode"
  echo "  (si ce n'est pas déjà fait), redémarre une 2e fois, puis vérifie : sudo sbctl status"
fi
