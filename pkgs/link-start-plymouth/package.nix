# Thème Plymouth « Link Start » (création originale) : phrase, tunnel de
# lumière, vérification des sens, puis « Bienvenue, <utilisateur> ».
# Images générées à la construction (gen.py), script dans link-start.script.
{
  lib,
  stdenvNoCC,
  python3,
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
    ];
  };

  nativeBuildInputs = [ (python3.withPackages (p: [ p.pillow ])) ];

  installPhase = ''
    runHook preInstall
    d=$out/share/plymouth/themes/link-start
    mkdir -p $d
    python3 gen.py $d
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
