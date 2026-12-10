{ config, ... }:

{
  sops.secrets."cloudflare/dns-api-token" = {
    sopsFile = ../../secrets/mocha.yaml;
  };

  security.acme = {
    acceptTerms = true;
    defaults = {
      email = "hello@isaacvargas.dev";
      dnsProvider = "cloudflare";
      dnsResolver = "1.1.1.1:53";
      credentialFiles."CF_DNS_API_TOKEN_FILE" = config.sops.secrets."cloudflare/dns-api-token".path;
    };
  };
}
