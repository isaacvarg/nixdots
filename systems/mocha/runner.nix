{ config, ... }:

let
  vmName = "forgejo-runner";
  tap = "vm-runner";
  hostAddress = "10.77.0.1";
  guestAddress = "10.77.0.2";
  guestMac = "02:00:00:00:77:02";
  forgejoIp4 = "100.88.244.27";
  forgejoIp6 = "fd7a:115c:a1e0::d63b:f41d";
  runnerUuid = "049cebd8-9b2c-4e81-860e-d3a4c6659aa3";
in
{
  sops.secrets."forgejo-runner/token" = {
    sopsFile = ../../secrets/mocha.yaml;
    owner = "microvm";
  };

  systemd.network.networks."20-${tap}" = {
    matchConfig.Name = tap;
    address = [ "${hostAddress}/24" ];
    networkConfig.IPv4Forwarding = true;
    linkConfig.RequiredForOnline = "no";
  };

  networking.nat = {
    enable = true;
    externalInterface = "ens3";
    internalInterfaces = [ tap ];
  };

  networking.firewall.interfaces.${tap}.allowedTCPPorts = [ 443 ];

  networking.firewall.extraCommands = ''
    iptables -t raw -N ${tap}-guard 2>/dev/null || true
    iptables -t raw -F ${tap}-guard
    iptables -t raw -C PREROUTING -i ${tap} -j ${tap}-guard 2>/dev/null \
      || iptables -t raw -A PREROUTING -i ${tap} -j ${tap}-guard
    iptables -t raw -A ${tap}-guard -d ${forgejoIp4} -p tcp --dport 443 -j RETURN
    iptables -t raw -A ${tap}-guard -d 100.64.0.0/10 -j DROP
    iptables -t raw -A ${tap}-guard -d 10.0.0.0/8 -j DROP
    iptables -t raw -A ${tap}-guard -d 172.16.0.0/12 -j DROP
    iptables -t raw -A ${tap}-guard -d 192.168.0.0/16 -j DROP
    iptables -t raw -A ${tap}-guard -d 169.254.0.0/16 -j DROP

    ip6tables -t raw -N ${tap}-guard 2>/dev/null || true
    ip6tables -t raw -F ${tap}-guard
    ip6tables -t raw -C PREROUTING -i ${tap} -j ${tap}-guard 2>/dev/null \
      || ip6tables -t raw -A PREROUTING -i ${tap} -j ${tap}-guard
    ip6tables -t raw -A ${tap}-guard -d ${forgejoIp6} -p tcp --dport 443 -j RETURN
    ip6tables -t raw -A ${tap}-guard -j DROP
  '';

  networking.firewall.extraStopCommands = ''
    iptables -t raw -D PREROUTING -i ${tap} -j ${tap}-guard 2>/dev/null || true
    iptables -t raw -F ${tap}-guard 2>/dev/null || true
    iptables -t raw -X ${tap}-guard 2>/dev/null || true
    ip6tables -t raw -D PREROUTING -i ${tap} -j ${tap}-guard 2>/dev/null || true
    ip6tables -t raw -F ${tap}-guard 2>/dev/null || true
    ip6tables -t raw -X ${tap}-guard 2>/dev/null || true
  '';

  microvm.vms.${vmName} = {
    autostart = true;

    config = {
      system.stateVersion = "26.11";

      networking.hostName = vmName;

      microvm = {
        hypervisor = "qemu";
        vcpu = 2;
        mem = 4096;

        interfaces = [
          {
            type = "tap";
            id = tap;
            mac = guestMac;
          }
        ];

        shares = [
          {
            source = "/nix/store";
            mountPoint = "/nix/.ro-store";
            tag = "ro-store";
            proto = "virtiofs";
          }
        ];

        volumes = [
          {
            image = "var.img";
            mountPoint = "/var";
            size = 30 * 1024;
          }
        ];

        credentialFiles."forgejo-runner-token" = config.sops.secrets."forgejo-runner/token".path;
      };

      networking.useNetworkd = true;
      networking.useDHCP = false;

      systemd.network.networks."10-eth" = {
        matchConfig.MACAddress = guestMac;
        address = [ "${guestAddress}/24" ];
        gateway = [ hostAddress ];
        dns = [
          "1.1.1.1"
          "1.0.0.1"
        ];
        networkConfig.IPv6AcceptRA = false;
      };

      systemd.network.networks."19-podman" = {
        matchConfig.Name = [
          "veth*"
          "podman*"
        ];
        linkConfig.Unmanaged = true;
      };

      virtualisation.podman = {
        enable = true;
        dockerSocket.enable = true;
      };

      services.forgejo-runner.instances.default = {
        enable = true;
        settings = {
          runner = {
            capacity = 1;
            labels = [
              "docker:docker://node:lts-bookworm"
              "ubuntu-latest:docker://node:lts-bookworm"
            ];
          };
          server.connections.default = {
            url = "https://git.isaacvargas.dev/";
            uuid = runnerUuid;
          };
        };
        secrets.server.connections.default.token_url = "/run/credentials/@system/forgejo-runner-token";
      };
    };
  };
}
