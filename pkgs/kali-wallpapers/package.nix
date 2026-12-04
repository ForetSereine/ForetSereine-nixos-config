# Tous les fonds d'écran de Kali (paquet kali-wallpapers, dépôt officiel) :
# chaque année depuis 2019.4, plus les anciens (BackTrack, Kali 1.x, 2.x…).
# Une seule version par fond : celle en 16:9 que Kali choisit (dossiers
# kali-16x9), soit ~125 images, ~170 Mo.
# Installés dans share/backgrounds/kali/, nommés <année>-<nom> :
# Bureau → clic droit → Paramètres du bureau → les choisir dans la liste.
{
  lib,
  stdenvNoCC,
  fetchFromGitLab,
}:
stdenvNoCC.mkDerivation {
  pname = "kali-wallpapers";
  version = "2026.1-unstable-2026-11";

  src = fetchFromGitLab {
    group = "kalilinux";
    owner = "packages";
    repo = "kali-wallpapers";
    rev = "903dfe1d797f8fb82245c536c652e6e5ad7d2fa1";
    # Seulement les images (pas les sources Blender/GIMP du dépôt)
    sparseCheckout = [
      "2019.4/backgrounds"
      "2020.4/backgrounds"
      "2022/backgrounds"
      "2023/backgrounds"
      "2024/backgrounds"
      "2025/backgrounds"
      "2026/backgrounds"
      "legacy/backgrounds"
    ];
    hash = "sha256-Ri8LPY3tCebXsTBuWmxLsyHk6dBQzXCFqd+2z4WKfco=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/backgrounds/kali
    for dir in */backgrounds/kali-16x9; do
      annee=''${dir%%/*}
      for f in "$dir"/*; do
        # Les dossiers kali-16x9 sont des liens vers les images : on copie l'image
        cp -L "$f" "$out/share/backgrounds/kali/$annee-$(basename "$f")"
      done
    done
    runHook postInstall
  '';

  meta = {
    description = "Fonds d'écran officiels de Kali Linux, toutes années confondues";
    homepage = "https://gitlab.com/kalilinux/packages/kali-wallpapers";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.all;
  };
}
