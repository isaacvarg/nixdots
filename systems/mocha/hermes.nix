{ config, ... }:
{
  imports = [ ../../modules/nixos/hermes.nix ];

  sops.secrets."hermes/env" = {
    sopsFile = ../../secrets/mocha.yaml;
    owner = "isaac";
  };

  services.hermes-agent = {
    environmentFiles = [ config.sops.secrets."hermes/env".path ];
    settings = {
      model = {
        provider = "nous";
        default = "anthropic/claude-haiku-4.5";
        base_url = "https://inference-api.nousresearch.com/v1";
      };
      fallback_providers = [
        {
          provider = "anthropic";
          model = "claude-haiku-4-5";
        }
      ];
    };
  };

  users.users.isaac.linger = true;
}
