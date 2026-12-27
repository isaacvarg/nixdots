{ config, pkgs, ... }:
{
  users.groups.notebook-deploy = {};
  users.users.notebook-deploy = {
    isSystemUser = true;
    group = "notebook-deploy";
  };
  systemd.services.notebook-deploy = {
    description = "Publish latest successful Luuma Notebook build";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ pkgs.coreutils pkgs.findutils pkgs.gh ];
    serviceConfig = {
      Type = "oneshot";
      User = "notebook-deploy";
      Group = "notebook-deploy";
      StateDirectory = "luuma-notebook";
      StateDirectoryMode = "0750";
      UMask = "0027";
      LoadCredential = "github-token:${config.sops.secrets."github/notebook-actions-read".path}";
      ExecStart = "${pkgs.bash}/bin/bash ${./deploy.sh}";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      TimeoutStartSec = "5min";
    };
  };
  systemd.timers.notebook-deploy = {
    description = "Check Luuma Notebook for new builds";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "30s";
      OnUnitInactiveSec = "2min";
      AccuracySec = "10s";
    };
  };
}
