# Thème Plymouth « Link Start » (création originale) : phrase, éclat de couleurs,
# vérification des sens, tunnel de lumière bleue, « Bienvenue, <utilisateur> ».
# Images générées à la construction (gen.py), script dans link-start.script.
# Fournit aussi l'écran de connexion assorti : fond (share/backgrounds/link-start)
# et thème GTK « Link-Start » pour lightdm-gtk-greeter (greeter.css, sur Kali-Dark).
{
  lib,
  stdenvNoCC,
  python3,
  kali-themes,
  phrase ? "LINK START",
  username ? "kali",
  hostname ? "kali",
}:
stdenvNoCC.mkDerivation {
  pname = "link-start-plymouth";
  version = "1.0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./gen.py
      ./link-start.script
      ./greeter.css
    ];
  };

  nativeBuildInputs = [ (python3.withPackages (p: [ p.pillow ])) ];

  installPhase = ''
    runHook preInstall
    d=$out/share/plymouth/themes/link-start
    mkdir -p $d
    python3 gen.py $d
    # Écran de connexion : fond (le tunnel en grand) et thème GTK
    install -Dm644 $d/connexion.png $out/share/backgrounds/link-start/connexion.png
    rm $d/connexion.png
    t=$out/share/themes/Link-Start
    install -Dm644 greeter.css $t/gtk-3.0/gtk.css
    substituteInPlace $t/gtk-3.0/gtk.css \
      --replace-fail @KALI_DARK@ ${kali-themes}/share/themes/Kali-Dark
    printf '[Desktop Entry]\nType=X-GNOME-Metatheme\nName=Link-Start\n' > $t/index.theme
    substitute link-start.script $d/link-start.script \
      --replace-fail @PHRASE@ ${lib.escapeShellArg phrase} \
      --replace-fail @USER@ ${lib.escapeShellArg username} \
      --replace-fail @HOST@ ${lib.escapeShellArg hostname}
    cat > $d/link-start.plymouth <<EOF
    [Plymouth Theme]
    Name=Link Start
    Description=Tunnel de lumière et vérification des sens
    ModuleName=script

    [script]
    ImageDir=$d
    ScriptFile=$d/link-start.script
    EOF
    runHook postInstall
  '';

  meta = {
    description = "Animation de démarrage Plymouth : tunnel de lumière et vérification des sens";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
  };
}
