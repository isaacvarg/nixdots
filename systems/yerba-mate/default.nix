{ config, pkgs, ... }:

{
  imports = [
      ./hardware-configuration.nix
      ./disk-config.nix
      ../../bundles/nixos/common.nix
      ../../bundles/nixos/server.nix
      ../../modules/nixos/hermes.nix
      ../../modules/nixos/sops.nix
   ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "yerba-mate";
  networking.networkmanager.enable = true;

  time.timeZone = "America/Los_Angeles";

  i18n.defaultLocale = "en_US.UTF-8";

  programs.fish.enable = true;

  users.mutableUsers = false;

  sops.secrets."isaac/hashed-password" = {
    sopsFile = ../../secrets/yerba-mate.yaml;
    neededForUsers = true;
  };

  users.users."isaac" = {
    isNormalUser = true;
    description = "isaac";
    extraGroups = [ "networkmanager" "wheel" ];
    shell = pkgs.fish;
    hashedPasswordFile = config.sops.secrets."isaac/hashed-password".path;
  };

  system.stateVersion = "26.05";
}
