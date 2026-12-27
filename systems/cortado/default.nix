{ config, lib, ... }:
let
  inherit (import ./settings.nix) tailnetIPv4;
  domain = "notebook.luuma.app";
  previewDomain = "preview.luuma.app";
  bindAddress = if validAddress then tailnetIPv4 else "127.0.0.1";
  octets = if builtins.isString tailnetIPv4 then lib.splitString "." tailnetIPv4 else [];
  validOctet = s: builtins.match "(0|[1-9][0-9]{0,2})" s != null && lib.toInt s <= 255;
  validAddress = builtins.length octets == 4 && builtins.all validOctet octets
    && builtins.head octets == "100"
    && lib.toInt (builtins.elemAt octets 1) >= 64 && lib.toInt (builtins.elemAt octets 1) <= 127;
in
{
  imports = [ ./base.nix ./deploy.nix ./preview.nix ../../modules/nixos/sops.nix ];
  assertions = [{
    assertion = validAddress;
    message = "Set systems/cortado/settings.nix tailnetIPv4 from tailscale ip -4 on this node.";
  }];

  sops.defaultSopsFile = ../../secrets/cortado.yaml;
  sops.secrets = {
    "cloudflare/dns-api-token" = {};
    "github/notebook-actions-read" = {};
    "isaac/hashed-password".neededForUsers = true;
  };
  users.mutableUsers = false;
  users.users.isaac.hashedPasswordFile = config.sops.secrets."isaac/hashed-password".path;

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 443 ];
  boot.kernel.sysctl."net.ipv4.ip_nonlocal_bind" = 1;
  security.acme = {
    acceptTerms = true;
    defaults.email = "hello@isaacvargas.dev";
    certs.${domain} = {
      extraDomainNames = [ previewDomain ];
      dnsProvider = "cloudflare";
      dnsResolver = "1.1.1.1:53";
      credentialFiles."CF_DNS_API_TOKEN_FILE" = config.sops.secrets."cloudflare/dns-api-token".path;
    };
  };
  services.caddy = {
    enable = true;
    openFirewall = false;
    globalConfig = "auto_https disable_redirects";
    virtualHosts."https://${previewDomain}" = {
      useACMEHost = domain;
      listenAddresses = [ bindAddress ];
      extraConfig = ''
        reverse_proxy 127.0.0.1:3101
        handle_errors {
          respond "Luuma preview is waiting for a healthy platform build." 503
        }
      '';
    };
    virtualHosts."https://${domain}" = {
      useACMEHost = domain;
      listenAddresses = [ bindAddress ];
      extraConfig = ''
        root * /var/lib/luuma-notebook/current
        header Cache-Control "private, no-cache"
        file_server
      '';
    };
  };
  users.users.caddy.extraGroups = [ "notebook-deploy" ];
}
