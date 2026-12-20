# Guide: network apps and the router

## Use this for
SWAG, CrowdSec, DDNS Updater, Gluetun, an NTP time server, and the router (UniFi and others):
how people reach the apps, and what is open to the internet.

## What it is
- **The front door (SWAG)**: one web proxy that answers on HTTPS and passes each name
  (`app.example.com`) to the right app. It gets and renews HTTPS certificates. Its `keys/` folder holds
  certificate private keys and `dns-conf/` a DNS provider token, so the helper always encrypts its copy.
- **CrowdSec** reads the front door's logs and blocks attackers. Its "bouncer" in SWAG does the blocking.
  Its credentials files hold passwords. If its data is lost, every bouncer must be added again.
- **DDNS Updater** keeps the home's DNS name pointed at the home's changing internet address. Its
  `config.json` holds DNS provider tokens.
- **Gluetun** is a VPN tunnel other containers send their traffic through (see `apps-media.md`).
- **NTP server** tells other devices the time. Little to keep, but devices that rely on it want it back fast.
- **The router** (for example a UniFi gateway) decides what the internet can reach: port forwards, firewall
  rules, VPN. The helper can only read it if the owner made a read-only account (`guides/access/`).
- **Ways in from the internet** are the most important thing to know. Each one must be secure and known:
  a port forward, the front door, a tunnel, a VPN, or UPnP (devices opening ports by themselves).

## How to tell
- Images or names match the `swag`, `crowdsec`, `ddns-updater`, `gluetun`, `ntp` profiles.
- The look's exposure findings (`model/exposure.conf`) list each way in it found, marked sure, likely or unknown.
- The router guess names the router model from one no-login request (for example `unifi-udm`).

## When something is wrong: look first
1. App unreachable by name but fine by address: the front door. `docker logs --tail 50 swag`
2. Certificate errors: SWAG's log shows the renewal attempt and why it failed.
3. Name points to the wrong place: DDNS Updater's own page shows the last update and any error.
4. Something blocked that should not be: `docker exec crowdsec cscli decisions list` (read-only list).
5. Not sure what is open: read the router's port forwards and firewall rules with the read-only account, or
   in its own page. Never test by opening more.

## Never suggest
- Opening or forwarding a port, turning on UPnP, or putting an app on the internet without the front door.
- Turning off CrowdSec, HTTPS or the front door's password protection to fix access.
- Giving the helper a router account that can change things. Read-only only.

## Sources
`containers/apps/swag.conf`, `crowdsec.conf`, `ddns-updater.conf`, `gluetun.conf`, `ntp.conf`;
`devices/unifi-udm/profile.conf`; `guides/access/unifi.md` (sources inside each).
