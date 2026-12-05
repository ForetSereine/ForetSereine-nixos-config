# Pour fond-anime :
#  - fenetre-bureau : fenêtre de type « bureau » (toujours sous les fenêtres et
#    la barre des tâches) dans laquelle mpv joue un fond d'écran vidéo ;
#  - icones-bureau : les icônes du bureau, transparentes, par-dessus le fond.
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

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./fenetre-bureau.py
      ./icones-bureau.py
    ];
  };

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
    install -Dm755 fenetre-bureau.py $out/bin/fenetre-bureau
    install -Dm755 icones-bureau.py $out/bin/icones-bureau
    patchShebangs $out/bin
    runHook postInstall
  '';

  meta = {
    description = "Fenêtre de bureau pour fond d'écran vidéo (mpv)";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "fenetre-bureau";
  };
}
