# Carte graphique NVIDIA (pilote propriétaire de NVIDIA).
# Réglé par settings.nix (`nvidia`, `prime`), que scripts/install.sh remplit
# tout seul d'après la carte détectée :
#   "aucune"   : pas de carte NVIDIA (ou pilote libre nouveau)
#   "recente"  : GTX 16xx, RTX 20xx et plus récentes → modules noyau « open »
#   "ancienne" : GTX 9xx / 10xx (Maxwell, Pascal, Volta) → branche 580, modules fermés
#
# Secure Boot : le noyau de NixOS ne vérifie pas la signature des modules, donc
# le pilote NVIDIA se charge sans rien signer (contrairement à Kali / MOK).
{ config, lib, ... }:
let
  cfg = config.machine.nvidia;
  nv = config.hardware.nvidia;
in
{
  options.machine.nvidia = {
    carte = lib.mkOption {
      type = lib.types.enum [
        "aucune"
        "recente"
        "ancienne"
      ];
      default = "aucune";
      description = "Génération de la carte NVIDIA, pour choisir le pilote.";
    };
    # Portable avec puce intégrée + NVIDIA (Optimus) : l'écran est géré par la
    # puce intégrée, la carte NVIDIA ne s'allume que pour ce qu'on lance avec
    # `nvidia-offload <programme>`. null sur un PC fixe.
    prime = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.submodule {
          options = {
            nvidiaBusId = lib.mkOption { type = lib.types.str; };
            intelBusId = lib.mkOption {
              type = lib.types.str;
              default = "";
            };
            amdgpuBusId = lib.mkOption {
              type = lib.types.str;
              default = "";
            };
          };
        }
      );
      default = null;
      example = {
        nvidiaBusId = "PCI:1:0:0";
        intelBusId = "PCI:0:2:0";
      };
      description = "Adresses PCI pour PRIME (portable Optimus), sinon null.";
    };
  };

  config = lib.mkIf (cfg.carte != "aucune") (
    lib.mkMerge [
      {
        services.xserver.videoDrivers = [ "nvidia" ];
        hardware.nvidia = {
          open = cfg.carte == "recente";
          branch = if cfg.carte == "recente" then "stable" else "legacy_580";
          modesetting.enable = true; # nécessaire à l'écran de connexion et à la mise en veille
          powerManagement.enable = true; # garde la mémoire vidéo pendant la veille
          nvidiaSettings = true; # outil « NVIDIA X Server Settings »
        };
      }
      # PC fixe (l'écran est branché sur la NVIDIA) : pilote chargé dès le tout
      # début du démarrage (« early KMS »). L'animation de démarrage s'affiche
      # directement sur la carte, sans changement d'écran en cours de route
      # (sinon : animation 1 seconde, puis écran noir).
      (lib.mkIf (cfg.prime == null) {
        boot.initrd.kernelModules = [
          "nvidia"
          "nvidia_modeset"
          "nvidia_uvm"
          "nvidia_drm"
        ];
        # Micrologiciel GSP (modules open) : indispensable au pilote, même au démarrage
        boot.initrd.extraFirmwarePaths = lib.optionals nv.gsp.enable (
          map (f: "nvidia/${nv.package.version}/${f}") [
            "gsp_ga10x.bin"
            "gsp_tu10x.bin"
          ]
        );
      })
      (lib.mkIf (cfg.prime != null) {
        hardware.nvidia.prime = {
          offload.enable = true;
          offload.enableOffloadCmd = true; # commande nvidia-offload
          inherit (cfg.prime) nvidiaBusId intelBusId amdgpuBusId;
        };
        # Éteint complètement la carte quand elle ne sert pas (Turing et plus récentes)
        hardware.nvidia.powerManagement.finegrained = cfg.carte == "recente";
      })
    ]
  );
}
