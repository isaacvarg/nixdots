{ ... }:

{
  networking.useNetworkd = true;
  networking.useDHCP = false;

  systemd.network.networks."10-wan" = {
    matchConfig.MACAddress = "fa:16:3e:0f:f8:ad";
    networkConfig = {
      DHCP = "ipv4";
      IPv6AcceptRA = false;
    };
    address = [ "2604:2dc0:202:300::c9d/128" ];
    routes = [
      { Destination = "2604:2dc0:202:300::/64"; }
      { Gateway = "2604:2dc0:202:300::1"; GatewayOnLink = true; }
    ];
  };
}
