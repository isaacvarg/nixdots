{ config, lib, pkgs, ... }:

let
  inherit (import ./settings.nix) enablePreviewDeploy;
  state = "/var/lib/luuma-preview";
  db = "luuma_preview";
  app = "luuma_app";
  deployer = "platform-deploy";
  process = user: {
    User = user;
    Group = user;
    SupplementaryGroups = [ "preview-release" ];
    PrivateTmp = true;
    ProtectHome = true;
    ProtectSystem = "strict";
    NoNewPrivileges = true;
    UMask = "0027";
  };
  databaseEnv = user: {
    PGHOST = "/run/postgresql";
    PGDATABASE = db;
    PGUSER = user;
    DATABASE_URL = "postgresql:///${db}?host=/run/postgresql&user=${user}";
  };
  releasePath = [ config.services.postgresql.package pkgs.nodejs_24 ];
in
{
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_17;
    settings.listen_addresses = lib.mkForce "";
    authentication = lib.mkForce ''
      local all postgres peer
      local ${db} ${db},${app} peer
      local all all reject
    '';
    ensureDatabases = [ db ];
    ensureUsers = [
      { name = db; ensureDBOwnership = true; }
      { name = app; }
    ];
  };

  users.groups = {
    luuma_app = {};
    luuma_preview = {};
    platform-deploy = {};
    preview-release = {};
  };
  users.users = {
    luuma_app = { isSystemUser = true; group = app; };
    luuma_preview = { isSystemUser = true; group = db; };
    platform-deploy = { isSystemUser = true; group = deployer; };
  };

  sops.secrets."github/platform-actions-read" = lib.mkIf enablePreviewDeploy {};
  security.polkit.enable = lib.mkIf enablePreviewDeploy true;
  security.polkit.extraConfig = lib.mkIf enablePreviewDeploy ''
    polkit.addRule(function(action, subject) {
      if (subject.user !== "platform-deploy" || action.id !== "org.freedesktop.systemd1.manage-units") return;
      var unit = action.lookup("unit"), verb = action.lookup("verb");
      if ((unit === "platform-migrate.service" && verb === "start") ||
          (unit === "platform-preview.service" && (verb === "restart" || verb === "stop"))) {
        return polkit.Result.YES;
      }
    });
  '';

  systemd.services.platform-preview = {
    description = "Luuma platform preview";
    wantedBy = [ "multi-user.target" ];
    after = [ "postgresql.service" ];
    requires = [ "postgresql.service" ];
    unitConfig.ConditionPathExists = "${state}/current/start.sh";
    environment = databaseEnv app // { HOST = "127.0.0.1"; PORT = "3101"; };
    path = releasePath;
    serviceConfig = process app // {
      WorkingDirectory = "${state}/current";
      ExecStart = "${pkgs.bash}/bin/bash ./start.sh";
      Restart = "on-failure";
      RestartSec = "3s";
      StateDirectory = "luuma-preview-app";
    };
  };

  systemd.services.platform-migrate = {
    description = "Apply Luuma preview database migrations";
    after = [ "postgresql.service" ];
    requires = [ "postgresql.service" ];
    environment = databaseEnv db;
    path = releasePath;
    serviceConfig = process db // {
      Type = "oneshot";
      WorkingDirectory = "${state}/candidate";
      ExecStart = "${pkgs.bash}/bin/bash ./migrate.sh";
      TimeoutStartSec = "3min";
    };
  };

  systemd.services.platform-deploy = lib.mkIf enablePreviewDeploy {
    description = "Deploy a successful luuma-hq/platform main build";
    after = [ "network-online.target" "postgresql.service" ];
    wants = [ "network-online.target" ];
    path = [ pkgs.gh pkgs.coreutils pkgs.findutils pkgs.curl pkgs.systemd pkgs.python3 ];
    serviceConfig = {
      Type = "oneshot";
      User = deployer;
      Group = "preview-release";
      StateDirectory = "luuma-preview";
      StateDirectoryMode = "0750";
      UMask = "0027";
      LoadCredential = "github-token:${config.sops.secrets."github/platform-actions-read".path}";
      ExecStart = "${pkgs.bash}/bin/bash ${./preview-deploy.sh}";
      TimeoutStartSec = "10min";
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      NoNewPrivileges = true;
    };
  };

  systemd.timers.platform-deploy = lib.mkIf enablePreviewDeploy {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnBootSec = "45s"; OnUnitInactiveSec = "2min"; AccuracySec = "10s"; };
  };
}
