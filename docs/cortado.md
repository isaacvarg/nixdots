# Cortado

Cortado is a NixOS host on DigitalOcean. Caddy serves the Luuma notebook and proxies the platform preview over Tailscale. PostgreSQL stores preview data.

From the root of this repository, build the bootstrap image on an x86-64 Linux builder with KVM:

```sh
nix build .#nixosConfigurations.cortado-bootstrap.config.system.build.digitalOceanImage
```

Once the host settings and encrypted configuration are in place, build the configured system:

```sh
nix build .#nixosConfigurations.cortado.config.system.build.toplevel
```
