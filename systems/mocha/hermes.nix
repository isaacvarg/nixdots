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
        default = "openai/gpt-6-luna";
        base_url = "https://inference-api.nousresearch.com/v1";
      };
      agent.reasoning_effort = "medium";
      fallback_providers = [
        {
          provider = "anthropic";
          model = "anthropic/claude-haiku-5.5";
        }
      ];
    };
  };

  users.users.isaac.linger = true;
}
