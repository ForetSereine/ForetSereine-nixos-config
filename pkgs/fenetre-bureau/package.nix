# Fenêtre de type « bureau » (toujours sous les fenêtres et la barre des
# tâches) dans laquelle mpv joue un fond d'écran vidéo. Utilisé par fond-anime.
{
  lib,
  stdenv,
  python3,
  gtk3,
  gobject-introspection,
  wrapGAppsHook3,
}:
stdenv.mkDerivation {
  pname = "fenetre-bureau";
  version = "1.0";

  src = ./fenetre-bureau.py;
  dontUnpack = true;

  nativeBuildInputs = [
    wrapGAppsHook3
    gobject-introspection
  ];
  buildInputs = [
    gtk3
    (python3.withPackages (p: [ p.pygobject3 ]))
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/fenetre-bureau
    patchShebangs $out/bin/fenetre-bureau
    runHook postInstall
  '';

  meta = {
    description = "Fenêtre de bureau pour fond d'écran vidéo (mpv)";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "fenetre-bureau";
  };
}
