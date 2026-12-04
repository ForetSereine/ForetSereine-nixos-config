# Ce qui est propre à la machine.
# scripts/install.sh les demande / les détecte et réécrit ce fichier à
# l'installation ; on peut aussi les changer à la main (puis `git add settings.nix`
# et `rebuild`). Par défaut, comme sur Kali : kali㉿kali
{
  username = "kali";
  hostname = "kali";
  # Disque système, EFFACÉ à l'installation (de préférence /dev/disk/by-id/…)
  disk = "/dev/nvme0n1";
  # Carte NVIDIA : "aucune", "recente" (GTX 16xx, RTX…) ou "ancienne" (GTX 9xx/10xx)
  nvidia = "aucune";
  # Portable Optimus (puce intégrée + NVIDIA) : adresses PCI, sinon null
  prime = null;
}
