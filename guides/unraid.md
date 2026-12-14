# Guide: Unraid

Rules and facts the helper AI uses on an Unraid box. Written by the project, checked against the
`unraid` library source. Where this guide and the live server disagree, the server wins: say so.
Tried on a real box: yes.

## How to recognise it (from a scan)
- `/etc/unraid-version` exists; platform line says `Unraid <version>`.
- `/boot` is a small USB flash drive; `/mnt/user`, `/mnt/disk1..N`, pools like `/mnt/cache`.
- Live state files in `/var/local/emhttp/` (`disks.ini`, `shares.ini`, `var.ini`).

## Where things live
| What | Where | Back up? |
| --- | --- | --- |
| OS settings, array assignment, shares, network, plugins | flash: `/boot/config/` | YES, always (small, critical) |
| Container templates (how to recreate each container) | `/boot/config/plugins/dockerMan/templates-user/my-*.xml` | YES (part of flash) |
| User Scripts | `/boot/config/plugins/user.scripts/scripts/<name>/script` | YES (part of flash) |
| App settings | `appdata` share, usually on a pool (`/mnt/user/appdata/<app>`) | YES |
| Docker image / directory | `system` share (`/mnt/user/system/docker`) | no: rebuilt from templates |
| VM disks | `domains` share | YES if VMs exist (not rebuildable) |
| VM settings | `system` share (`libvirt.img`) | yes if VMs exist |
| Install ISOs | `isos` share | no: download again |
| Logs | `/var/log` is in RAM, gone after reboot | only if asked |

## Things to know
- Parity protects against a failed disk. It is NOT a backup: deletes and ransomware hit parity too.
- The flash drive is the single most important small backup. Without it, array order and settings must be redone by hand.
- `/mnt/user` is all disks and pools merged. `/mnt/diskN` is one disk. Same files, two views.
- Containers are rebuilt from their `my-*.xml` template plus their appdata folder.
- The Appdata Backup plugin, if installed, already backs up appdata, flash and templates: watch it, do not replace it.
- Notifications can go through Unraid's own notify script (`/usr/local/emhttp/webGui/scripts/notify`).

## Never suggest
- Copying between a disk path (`/mnt/diskN/...`) and a user share path (`/mnt/user/...`) in one command: it can destroy files.
- Tools > New Config, changing parity, disk assignments, or editing `super.dat`.
- Formatting or clearing a disk, or "fixing" a disabled disk by rebuilding without the owner reading the docs first.
- Opening the web GUI or SSH to the internet.
- Writing into `/boot` beyond the tool's own folder, or changing `/boot/config/*.cfg` files.
