{ config, ... }:

let
  domain = "git.isaacvargas.dev";
  tailnetAddresses = [
    "100.88.244.27"
    "[fd7a:115c:a1e0::d63b:f41d]"
  ];
in
{
  users.users.git = {
    isSystemUser = true;
    group = "git";
    home = config.services.forgejo.stateDir;
    useDefaultShell = true;
  };

  users.groups.git = { };

  services.forgejo = {
    enable = true;
    user = "git";
    group = "git";

    database = {
      type = "postgres";
      createDatabase = true;
      user = "git";
      name = "git";
    };

    lfs.enable = true;

    settings = {
      server = {
        DOMAIN = domain;
        ROOT_URL = "https://${domain}/";
        HTTP_ADDR = "127.0.0.1";
        HTTP_PORT = 3000;
        SSH_DOMAIN = domain;
      };
      service.DISABLE_REGISTRATION = true;
      session.COOKIE_SECURE = true;
      packages.ENABLED = true;
      actions.ENABLED = true;
    };
  };

  security.acme.certs.${domain} = { };

  services.caddy.virtualHosts."https://${domain}" = {
    useACMEHost = domain;
    listenAddresses = tailnetAddresses;
    extraConfig = ''
      reverse_proxy 127.0.0.1:3000
    '';
  };
}
