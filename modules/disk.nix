# Partitionnement disko : le disque système, GPT, ESP 1 Gio, btrfs avec sous-volumes.
# Disque choisi par install.sh (settings.nix → `disk`), de préférence par son
# identifiant stable /dev/disk/by-id/… (avec deux NVMe, nvme0n1 et nvme1n1
# peuvent s'inverser d'un démarrage à l'autre).
# ⚠ L'installation EFFACE ce disque en entier. Les autres disques (Windows…)
#   ne sont pas touchés.
{ config, lib, ... }:
let
  mountOptions = [
    "compress=zstd" # compression transparente : moins d'espace occupé, moins d'écritures
    "noatime"
    "discard=async"
  ];
in
{
  options.machine.disk.device = lib.mkOption {
    type = lib.types.str;
    example = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_S64ANS0T123456";
    description = "Disque système (sera entièrement effacé par disko).";
  };

  config.disko.devices.disk.main = {
    type = "disk";
    device = config.machine.disk.device;
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "btrfs";
            extraArgs = [ "-f" ];
            subvolumes = {
              "@" = {
                mountpoint = "/";
                inherit mountOptions;
              };
              "@home" = {
                mountpoint = "/home";
                inherit mountOptions;
              };
              "@nix" = {
                mountpoint = "/nix";
                inherit mountOptions;
              };
              "@log" = {
                mountpoint = "/var/log";
                inherit mountOptions;
              };
            };
          };
        };
      };
    };
  };
}
