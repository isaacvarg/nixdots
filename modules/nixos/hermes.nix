{ hermes-agent, ... }:

{
  imports = [ hermes-agent.nixosModules.default ];

  services.hermes-agent = {
    enable = true;
    addToSystemPackages = true;
  };

  users.users.isaac.extraGroups = [ "hermes" ];
  users.users.hermes.extraGroups = [ "systemd-journal" ];
}
