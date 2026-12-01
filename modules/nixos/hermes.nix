{ config, pkgs, hermes-agent, ... }:

let
  cfg = config.services.hermes-agent;
in
{
  imports = [ hermes-agent.nixosModules.default ];

  services.hermes-agent = {
    enable = true;
    addToSystemPackages = true;
    user = "isaac";
    group = "users";
    createUser = false;
  };

  environment.systemPackages = [ pkgs.python3 ];

  systemd.tmpfiles.rules = [
    "L /home/isaac/.hermes - - - - ${cfg.stateDir}/.hermes"
  ];
}
