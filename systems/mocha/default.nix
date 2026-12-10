{ config, lib, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./disk-config.nix
    ./network.nix
    ./acme.nix
    ./caddy.nix
    ./forgejo.nix
    ./runner.nix
    ../../bundles/nixos/common.nix
    ../../modules/nixos/openssh.nix
    ../../modules/nixos/tailscale.nix
    ../../modules/nixos/sops.nix
    ../../modules/nixos/hermes.nix
  ];

  boot.loader.grub.enable = true;

  networking.hostName = "mocha";

  services.openssh.openFirewall = lib.mkForce false;

  zramSwap.enable = true;

  time.timeZone = "UTC";

  i18n.defaultLocale = "en_US.UTF-8";

  programs.fish.enable = true;

  environment.systemPackages = with pkgs; [
    curl
    wget
    htop
    tmux
  ];

  users.mutableUsers = false;

  sops.secrets."isaac/hashed-password" = {
    sopsFile = ../../secrets/mocha.yaml;
    neededForUsers = true;
  };

  users.users."isaac" = {
    isNormalUser = true;
    description = "isaac";
    extraGroups = [ "wheel" ];
    shell = pkgs.fish;
    hashedPasswordFile = config.sops.secrets."isaac/hashed-password".path;
  };

  system.stateVersion = "26.11";
}
