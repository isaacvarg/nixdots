{ config, hermes-agent, ... }:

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

  systemd.tmpfiles.rules = [
    "L /home/isaac/.hermes - - - - ${cfg.stateDir}/.hermes"
  ];
}
