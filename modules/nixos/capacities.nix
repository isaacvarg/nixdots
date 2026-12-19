{ pkgs,... }:

{
   environment.systemPackages = with pkgs; [
    capacities 
  ];

}
