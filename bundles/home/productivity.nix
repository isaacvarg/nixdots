{ pkgs, tomecraft, ... }:

{
  imports = [
    ../../modules/home/artcraft.nix
  ];

  home.packages = [
    pkgs.obsidian
    tomecraft.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
