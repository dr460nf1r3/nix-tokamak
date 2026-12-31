{ lib, modulesPath, ... }:
{
  imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-graphical-calamares-plasma6.nix" ];

  isoImage.edition = "tokamak";

  services.desktopManager.tokamak.enable = true;

  # ZFS often lags behind the kernel and is not needed to try the desktop.
  boot.supportedFilesystems.zfs = lib.mkForce false;
}
