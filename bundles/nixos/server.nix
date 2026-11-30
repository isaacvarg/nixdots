{ pkgs, ... }:

{
  imports = [
    ../../modules/nixos/openssh.nix
    ../../modules/nixos/docker.nix
    ../../modules/nixos/llm-cache.nix
    ../../modules/nixos/tailscale.nix
  ];

  environment.systemPackages = with pkgs; [
    curl
    wget
    htop
    tmux
  ];
}
