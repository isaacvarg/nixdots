# NixOS VPS Plan: mocha

Nov 23, 2026 · @Isaac · updated Dec 10, 2026

## Summary

`mocha` is a new NixOS host on an OVH VPS. Private services are reachable only over Tailscale, and public sites go through Caddy on ports 80/443. Cloudflare is used for DNS only. Everything is declared in the public `.nixdots` flake (`isaacvarg/nixdots`), edited on my laptop, pushed to GitHub and pulled on mocha.

**Goals:** replace the Ubuntu + Arcane + Cloudflare Zero Trust setup, host a private Forgejo with CI and LFS, run Hermes as an assistant that can suggest changes, and serve public and client sites on my own domains.

| Area | Decision | Why |
| --- | --- | --- |
| Host | `mocha`, at `systems/mocha` and `nixosConfigurations.mocha` in `.nixdots` | Declarative, versioned in git, atomic rollback. Name matches `latte` |
| Hardware | OVH VPS: 6 vCPU, ~12 GB RAM, 100 GB disk, BIOS boot, `/dev/kvm` present | Measured on the box. Confirm the plan name in the OVH order |
| Private access | Tailscale (sign in with GitHub) | Keeps "only my GitHub account", git over SSH works natively, no third-party proxy |
| Admin SSH | OpenSSH on `tailscale0` only, keys only, shared with Forgejo through the `git` user | One daemon, plain clone URLs (`git@mocha:me/repo`), existing keys |
| Private HTTPS | Own domain names (e.g. `git.<domain>`) pointing at mocha's `100.x` Tailscale IP, certificates through `security.acme` DNS-01 with Cloudflare | Cloudflare DNS is supported by lego |
| Public sites | Caddy on 80/443, automatic Let's Encrypt (HTTP-01) | Own domains, no Cloudflare proxy |
| Cloudflare | DNS only. No proxy, no Zero Trust | Tailscale covers private, Caddy covers public |
| Services | Native NixOS modules first, containers only when needed | Rollback, systemd hardening, nothing outside the config |
| Container engine | Podman | No root daemon |
| Client sites | Next.js. Images built by Forgejo CI, pushed to Forgejo's registry, run rootless with `quadlet-nix` | Client releases don't touch `.nixdots`. Each site isolated under its own user |
| Arcane | Dropped for now. Possible later for private stacks | See "Later options" |
| Git forge | Forgejo, private, tailnet-only, LFS on local disk, container registry on | Repos I don't want on public GitHub, plus client images |
| CI | `forgejo-runner` inside a microVM (`microvm.nix`), one job at a time | `/dev/kvm` exists. A VM boundary protects against malicious npm packages in client builds |
| Deploys | Laptop → GitHub → `nixos-rebuild switch --refresh --flake github:isaacvarg/nixdots#mocha` on mocha | Matches my current workflow. Public repo, so no deploy key |
| Repo visibility | `.nixdots` stays public, client domains included | Layout isn't a secret, and domains are already in certificate transparency logs. Secrets stay sops-encrypted |
| Hermes | Runs as `isaac`. Sudo needs a password, no push credentials on mocha | A separate user made paths and permissions awkward |
| Backups | Deferred | Not needed yet. See "Backups" |

## Architecture

Only Caddy is reachable from the internet. Everything private listens on `tailscale0` or localhost, behind a default-deny firewall.

&#91;embedded content: network layout · three zones on one VPS\]

- **Public interface:** 80 and 443 open, Caddy only. Caddy proxies client sites to their containers on localhost.
- **tailscale0:** OpenSSH (admin and Forgejo git), Forgejo web and Hermes.
- **Localhost / separate users:** Postgres, client site containers and decrypted secrets.
- **microVM:** the CI runner, with its own kernel.
- **OVH network firewall:** mirrors the same rules as a second layer.

## Host, install and deploys

### Hardware

| | Value |
| --- | --- |
| CPU | 6 vCPU, VT-x, nested virtualization available |
| RAM | ~12 GB, no swap on the Ubuntu image |
| Disk | 100 GB, single disk `/dev/sda` |
| Firmware | BIOS (no `/sys/firmware/efi`) |

### Disk layout (disko)

- GPT on `/dev/sda`:
  - 1 MB BIOS boot partition (`EF02`) for GRUB.
  - 1 GB ext4 `/boot`.
  - The rest as btrfs, subvolumes `/`, `/nix`, `/var` and `/home`, mounted with `compress=zstd,noatime`. Subvolumes share free space, so no guessing a size for `/nix`.
- GRUB installed to `/dev/sda`.
- Swap through `zramSwap.enable`. Add a swapfile later if builds run out of memory.
- `nix.gc.automatic` weekly, deleting generations older than 14 days, plus `nix.optimise.automatic`.

### Networking

Recorded from the Ubuntu image on Dec 9, 2026:

| | Value |
| --- | --- |
| Interface | `ens3`, MAC `fa:16:3e:0f:f8:ad` |
| IPv4 | `40.160.153.157/32`, gateway `40.160.153.1`, from DHCP |
| IPv6 | `2604:2dc0:202:300::c9d/128`, static |
| IPv6 gateway | `2604:2dc0:202:300::1`, on-link through `2604:2dc0:202:300::/64` |

- Use systemd-networkd and match the interface by MAC, so a different interface name under NixOS doesn't break networking.
- IPv4: DHCP.
- IPv6: static address, a `/64` on-link route and a default route via `2604:2dc0:202:300::1`.
- These addresses stay in plain Nix config. They're public through DNS anyway, and sops secrets are decrypted at boot, so they can't feed options Nix evaluates at build time.

### Status

Updated Dec 10, 2026. To continue in a new session, point Claude at this file.

- **Done:** install steps 1–10 and rollout phase 1 (Base). mocha runs NixOS, is on the tailnet with key expiry off, and SSH is reachable only over Tailscale (`ssh isaac@mocha`). Public port 22 is closed.
- oolong and latte run Tailscale too, through `modules/nixos/tailscale.nix`.
- Phase 2 (Secrets) done: Cloudflare DNS token (Zone Read + DNS Edit on `isaacvargas.dev`, limited to mocha's IPs) is in `secrets/mocha.yaml` as `cloudflare/dns-api-token`, and not wired into any service yet. gitleaks runs as a pre-commit hook from `.githooks`, enabled for `~/.nixdots` and `~/nixdots` through `modules/home/git.nix`.
- Phase 3 (Forgejo) done: `https://git.isaacvargas.dev`, tailnet only. Config in `systems/mocha/forgejo.nix`, `acme.nix` and `caddy.nix`. Cloudflare has grey-cloud `A`/`AAAA` records for `git` pointing at mocha's Tailscale IPs (`100.88.244.27`, `fd7a:115c:a1e0::d63b:f41d`). Caddy binds only those IPs, with `ip_nonlocal_bind` so it can start before Tailscale. Forgejo runs as `git`, admin user is `isaacvarg`, clone URLs are `git@git.isaacvargas.dev:isaacvarg/<repo>.git`.
- Forgejo's CLI isn't on PATH. Find it with `systemctl cat forgejo | grep -o '/nix/store/[^ ]*/bin/forgejo' | head -1`, then run it as `sudo -u git <path> --work-path /var/lib/forgejo --config /var/lib/forgejo/custom/conf/app.ini ...`.
- Phase 4 (Caddy and static sites) skipped for now: no sites to move yet. Ports 80/443 stay closed until there is one.
- Phase 5 (Runner) done: `systems/mocha/runner.nix`. microVM `forgejo-runner` (qemu, 2 vCPU, 4 GB, 30 GB `/var`), Podman, capacity 1, labels `docker` and `ubuntu-latest` on `node:lts-bookworm`, no host label. Token in sops as `forgejo-runner/token`, passed to the VM as a systemd credential; UUID is in the Nix config. VM is on `vm-runner` (`10.77.0.1` host, `10.77.0.2` guest) with NAT out `ens3`. A raw-table guard drops VM traffic to the tailnet, private and link-local ranges and all IPv6, except Forgejo on 443. Tested with a workflow in `runner-test`: internet and Forgejo reachable, mocha SSH and OVH metadata blocked.
- Runner VM gotcha: match the guest NIC by MAC, not `Type = "ether"`, or networkd grabs Podman's veths and job containers lose network.
- **Next:** phase 7 (Hermes) or phase 8 (Backups). Phase 6 waits for a client site.
- `isaac`'s mocha password is in 1Password. The host key's private half is in 1Password as `mocha-sops-host-key`. Local copies in `~/mocha-extra` were removed.

**Reinstalling:** the host key lives on mocha at `/var/lib/sops-nix/key.txt`. To reinstall, restore it from 1Password into `~/mocha-extra` as below, and check it prints `age1gskgr7qhtulmr0wdtq5jfq0tz35jujvrn5wp7nvtgmucayd9hgmqee2j6j`. Don't generate a new key: `secrets/mocha.yaml` is encrypted to this one. Public port 22 is closed, so a reinstall needs it reopened first or has to run from OVH rescue mode.

```bash
install -d -m 700 ~/mocha-extra/var/lib/sops-nix
op read "op://Private/mocha-sops-host-key/password" > ~/mocha-extra/var/lib/sops-nix/key.txt
chmod 600 ~/mocha-extra/var/lib/sops-nix/key.txt
age-keygen -y ~/mocha-extra/var/lib/sops-nix/key.txt
```

### Install

The config lives in `systems/mocha/` (`default.nix`, `disk-config.nix`, `network.nix`, `hardware-configuration.nix`). It reuses `modules/nixos/openssh.nix`, `tailscale.nix` and `sops.nix`, but not the server bundle, since that pulls in Docker. Like yerba-mate, `isaac`'s password comes from sops with `users.mutableUsers = false`, so the host key and `secrets/mocha.yaml` must exist before installing.

1. **Host age key.** Done once already. Don't run this again: on a new computer, restore the key from 1Password as described under "Status". Generate it on the laptop, so nixos-anywhere can copy it onto mocha during the install:

   ```bash
   install -d -m 700 ~/mocha-extra/var/lib/sops-nix
   age-keygen -o ~/mocha-extra/var/lib/sops-nix/key.txt
   age-keygen -y ~/mocha-extra/var/lib/sops-nix/key.txt
   ```

   Back up the private half to 1Password:

   ```bash
   op item create --category password --vault Private --title mocha-sops-host-key \
     "password=$(grep AGE-SECRET-KEY ~/mocha-extra/var/lib/sops-nix/key.txt)"
   ```

2. **`.sops.yaml`.** Add the public key as `&mocha`, plus a creation rule for `^secrets/mocha\.yaml$` with `*isaac` and `*mocha`.

3. **Password secret.** Hash a password with `mkpasswd -m yescrypt`, then create the file:

   ```bash
   SOPS_AGE_KEY=$(op read "op://Private/sops-age-key/password") sops secrets/mocha.yaml
   ```

   ```yaml
   isaac:
     hashed-password: $y$...
   ```

4. **Build check.** `git add` the new files, then `nixos-rebuild build --flake .#mocha`.

5. **Install.** Keep the OVH KVM console open. This wipes the Ubuntu install:

   ```bash
   nix run github:nix-community/nixos-anywhere -- \
     --flake .#mocha \
     --target-host ubuntu@40.160.153.157 \
     --extra-files ~/mocha-extra \
     --generate-hardware-config nixos-generate-config ./systems/mocha/hardware-configuration.nix
   ```

   It kexecs into an installer, partitions with disko, replaces `hardware-configuration.nix` with one generated on mocha, installs and reboots. Rescue mode is the fallback.

6. **First login.** The host key changed, so run `ssh-keygen -R 40.160.153.157` first, then `ssh isaac@40.160.153.157`.

7. **Join the tailnet.** `sudo tailscale up`, open the printed URL and sign in with GitHub. In the Tailscale admin console, turn off key expiry for mocha.

8. **Check tailnet access** from the laptop: `ssh isaac@mocha`.

9. **Close public port 22.** In `systems/mocha/default.nix` add `services.openssh.openFirewall = lib.mkForce false;` (and `lib` to the function args). Commit it together with the generated `hardware-configuration.nix`, push, then on mocha over the tailnet:

   ```bash
   sudo nixos-rebuild switch --refresh --flake github:isaacvarg/nixdots#mocha
   ```

10. **Clean up** the local copy of the host key: `rm -rf ~/mocha-extra`.

### Deploy flow

1. Edit the `mocha` host in `.nixdots` on my laptop.
2. Push to GitHub.
3. On mocha, over SSH on the tailnet: `sudo nixos-rebuild switch --refresh --flake github:isaacvarg/nixdots#mocha`. No checkout needed. `--refresh` makes Nix fetch the latest commit instead of a cached one up to an hour old.
4. If something breaks: `nixos-rebuild switch --rollback`, or pick the previous generation at boot from the OVH console.

- **Later:** `system.autoUpgrade` with the same flake ref. Start manual.
- **Later:** `deploy-rs` for automatic rollback when a deploy breaks connectivity, and `impermanence`.

### Secrets

- `sops-nix` with a host age key derived from mocha's SSH host key. Encrypted in the repo, decrypted to `/run/secrets`.
- Secrets so far: Cloudflare API token (DNS edit for my zones only), hashed console password for `isaac`, Forgejo runner token.
- Secrets are owned by the service that uses them, not by `isaac`, since Hermes runs as `isaac`.
- The repo is public, so plaintext secrets must never be committed. Add a `gitleaks` pre-commit check. If an age key ever leaks, rotate the secrets themselves, not just the key: old encrypted files stay in git history.

### Backups

Deferred. Until they exist, Forgejo data lives only on mocha. Stopgaps:

- Keep important repos cloned on my laptop or mirrored to a private GitHub repo.
- Take an OVH snapshot before risky changes.

When set up: `services.restic.backups` covering Forgejo's data directory plus a Postgres dump, sent to storage off the VPS (target not chosen yet).

## Services

Each service is a native NixOS module where one exists. Which network interface it listens on decides whether it's public or private.

### Tailscale and SSH

- Sign in to the tailnet with GitHub. Tailscale ACLs limit which of my devices can reach what.
- OpenSSH listens on `tailscale0` only, keys only.
- Forgejo shares that sshd: keys added in Forgejo's web UI go on the `git` user and can only run `forgejo serv`. `isaac@mocha` gets a shell, `git@mocha` gets Forgejo.
- If Tailscale breaks, the OVH KVM console is the way back in, using the hashed password from sops.

### Private HTTPS

- `security.acme` with `dnsProvider = "cloudflare"` and DNS-01, so Let's Encrypt never needs to reach mocha.
- Cloudflare records like `git.<domain>` point at mocha's `100.x` Tailscale IP, set to DNS only (not proxied).
- Fallback: `mocha.<tailnet>.ts.net` through `tailscale serve`.

### Caddy: public sites

- Caddy listens on 80/443, routes each request by hostname and gets certificates from Let's Encrypt over HTTP-01.
- Adding a site: point the domain's A/AAAA records at mocha (DNS only in Cloudflare), then add a `services.caddy.virtualHosts."domain"` entry.
- Static sites: Caddy serves the files. Next.js sites: `reverse_proxy` to the site's container on localhost.
- Caddy only has virtual hosts for public sites. Private services aren't on the public interface, so even a request with the right Host header can't reach them.
- No CDN or bot filtering. OVH's anti-DDoS covers volumetric attacks.

### Forgejo

- `services.forgejo` with Postgres. Tailnet-only, `DISABLE_REGISTRATION = true`.
- Git LFS on local disk. Move to S3-compatible storage if it outgrows the 100 GB disk.
- Container registry (packages) on, for client site images.
- Mirroring to or from GitHub still works, since those connections are outbound.

### CI runner

- `forgejo-runner` inside a microVM declared with `microvm.nix`, roughly 2 vCPU and 4 GB RAM. Podman runs jobs inside the VM.
- The VM has no access to Forgejo's data or mocha's secrets, only its runner token.
- Never use the `host` label. One job at a time. Registered only for my own repos.
- Fallback if the microVM causes trouble: rootless Podman under a dedicated user on the host.
- Watch disk use: runner VM, container images and `/nix` share the same 100 GB.

### Client sites (Next.js)

- Static exports (`output: 'export'`) are served directly by Caddy.
- Dynamic sites (SSR, API routes, ISR):
  1. The client's repo on Forgejo has a CI workflow that builds a Next.js standalone image.
  2. CI pushes the image to Forgejo's registry.
  3. mocha runs it rootless with `quadlet-nix`, one Linux user per site, listening on a localhost port.
  4. Caddy proxies the site's domain to that port.
- Sites that need a database get their own database and role in the shared Postgres, or their own container.

### Later options

- **Compose + Arcane** for stacks I don't want in the public repo: enable Podman's Docker-compatible socket and run Arcane alongside the Nix-managed services. Its stacks live in Arcane's data directory, not git. Caddy can `import` a file that only exists on mocha (e.g. `/etc/caddy/private/*.caddy`) to route those domains. Trade-off: Arcane needs the container socket, which is effectively root.

## Hermes agent

Hermes runs as `isaac` through `modules/nixos/hermes.nix`, the same module yerba-mate uses. It is a fresh, personal instance, separate from the work instance on yerba-mate, with its own config and chat bot tokens. The Hermes desktop app connects to it over SSH (`isaac@mocha`). It can read and write files freely, but nothing it writes reaches the running system until I deploy it.

|  | Hermes can | Hermes cannot |
| --- | --- | --- |
| Files | Read and write anything `isaac` can | Read secrets owned by services, or other services' data |
| System | Read `/run/current-system`, `/nix/store`, logs | Use sudo: it needs a password, and Hermes has no terminal to reuse a sudo session |
| Nix | Run `nix build`, `nix flake check`, `nixos-rebuild build` | Run `nixos-rebuild switch` |
| Git | Commit to `hermes/*` branches in `~/nixdots` | Push to GitHub: mocha has no push credentials |

Keep in mind: anything `isaac` can read, Hermes can read. Don't leave credentials in `isaac`'s home on mocha.

### Suggestion workflow

1. Hermes keeps a clone of `.nixdots` at `/home/isaac/nixdots`. The repo is public, so it clones without credentials.
2. It commits ideas to `hermes/*` branches and checks them with `nixos-rebuild build --flake .#mocha`.
3. On my laptop, add the clone as a remote once: `git remote add hermes mocha:nixdots`.
4. `git fetch hermes`, review its branches, and cherry-pick or merge what I like.
5. Push to GitHub and deploy as usual.

Alternative: give Hermes a Forgejo token that can only write to one repo, and review its branches in the web UI.

### Chat gateways

Hermes's chat gateways (Telegram, Discord, etc.) accept untrusted input, which opens it to prompt injection. Allowlist only my own account, and use Hermes's sandboxed terminal backend for anything that runs untrusted code.

## Concepts explained

| Concept | What it is | Verdict |
| --- | --- | --- |
| Nix runs a service | A NixOS module (`services.forgejo.enable = true;`) installs, configures and runs it as a sandboxed systemd unit | **Upgrade.** Versioned, rollback-able, hardened. Versions follow nixpkgs, so there can be a short lag |
| Nix runs containers | `virtualisation.oci-containers` declares each container in Nix, run as a systemd unit | **Upgrade over Arcane.** Runs containers as root by default, so a container escape is root on the host |
| Quadlet / `quadlet-nix` | Quadlet is Podman's systemd integration (`.container`, `.network`, `.pod` files). `quadlet-nix` declares them in Nix, including rootless ones | **Used for client sites.** A container escape lands as that site's user, not root |
| Podman | Docker-compatible engine with no root daemon | **Modest upgrade** on its own. Real gain comes from running rootless |
| microVM | A lightweight VM with its own kernel (`microvm.nix`), needs `/dev/kvm` | **Used for the CI runner.** Much stronger isolation than a container |
| Reverse proxy | One process on 80/443 that routes each request by hostname and handles TLS | Required for multiple public sites on one IP |
| Caddy vs Traefik | Traefik auto-discovers containers through labels, usually via the Docker socket (effectively root). Caddy is simple, with automatic HTTPS | **Caddy.** Nix already declares everything |
| Tailscale (private) | WireGuard mesh VPN; services listen only on `tailscale0` | **Upgrade over Cloudflare Access.** Native git SSH, no proxy decrypting traffic |
| Tailscale Funnel (public) | Exposes a tailnet service to the internet | **No.** `*.ts.net` names only, limited ports, bandwidth limits |
| lego / DNS-01 | lego is the ACME client behind `security.acme`. DNS-01 proves domain ownership with a TXT record set through the DNS provider's API | **Used for private HTTPS**, since Let's Encrypt can't reach tailnet-only services |

**Core security idea:** which interface a service listens on decides whether it's private, together with a default-deny firewall. Opening 80/443 to Caddy exposes only what Caddy routes to.

## Rollout plan

Build in this order, and keep the old VPS running until each piece has moved.

- [x] **1. Base:** `systems/mocha`, disko, nixos-anywhere, sops host key and `isaac` password, SSH, firewall, Tailscale, zram, gc. Confirm tailnet access, then close public port 22
- [x] **2. Secrets:** Cloudflare token, gitleaks pre-commit
- [x] **3. Forgejo:** Postgres, tailnet-only, private HTTPS via DNS-01, LFS on local disk, registry on, registration off
- [ ] **4. Caddy and static sites:** open 80/443, move static sites over one at a time, then update DNS
- [x] **5. Runner:** `forgejo-runner` in a microVM, one job at a time
- [ ] **6. Client Next.js sites:** CI image builds, `quadlet-nix` rootless containers, Caddy routes, then DNS
- [ ] **7. Hermes:** service as `isaac`, `~/nixdots` clone, remote on the laptop
- [ ] **8. Backups:** restic to storage off the VPS (deferred)
- [ ] **9. Decommission the old VPS** after a final backup

## Open questions

- [x] DNS host: Cloudflare (DNS only), supported by lego
- [x] Repo visibility: `.nixdots` is public; no deploy key, client domains stay in it
- [x] `/dev/kvm`: present, so the runner goes in a microVM
- [x] Specs: 6 vCPU, ~12 GB RAM, 100 GB disk, BIOS boot
- [x] Client sites: Next.js, some dynamic. CI-built containers
- [ ] Confirm the OVH plan name in the order (specs look smaller than expected for VPS-3)
- [x] IPv6 address and gateway: recorded under "Networking"
- [ ] Do any client sites need a database?
- [ ] Backup target (later)
