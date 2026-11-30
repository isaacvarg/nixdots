{ pkgs, ... }:

{
  imports = [
      ./hardware-configuration.nix
      ./disk-config.nix
      ../../bundles/nixos/common.nix
      ../../bundles/nixos/server.nix
      ../../modules/nixos/hermes.nix
   ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "yerba-mate";
  networking.networkmanager.enable = true;

  time.timeZone = "America/Los_Angeles";

  i18n.defaultLocale = "en_US.UTF-8";

  programs.fish.enable = true;

  users.users."isaac" = {
    isNormalUser = true;
    description = "isaac";
    extraGroups = [ "networkmanager" "wheel" ];
    shell = pkgs.fish;
  };

  system.stateVersion = "26.05";
}
