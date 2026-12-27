{ modulesPath, pkgs, ... }:
{
  imports = [
    ./base.nix
    (modulesPath + "/virtualisation/digital-ocean-image.nix")
  ];
  networking.firewall.allowedTCPPorts = [ 22 ];
  security.sudo.wheelNeedsPassword = false;
  environment.systemPackages = [ pkgs.age ];
}
