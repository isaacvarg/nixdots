{ lib, modulesPath, ... }:
{
  imports = [
    (modulesPath + "/virtualisation/digital-ocean-config.nix")
    ../../bundles/nixos/common.nix
    ../../modules/nixos/openssh.nix
  ];
  networking.hostName = "cortado";
  networking.firewall.enable = true;
  virtualisation.digitalOcean.rebuildFromUserData = false;
  virtualisation.digitalOcean.setSshKeys = false;
  services.openssh.openFirewall = lib.mkForce false;
  services.tailscale.enable = true;
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 22 ];
  users.users.isaac = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
  };
  time.timeZone = "UTC";
  zramSwap.enable = true;
  system.stateVersion = "26.11";
}
