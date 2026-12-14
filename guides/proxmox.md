# Guide: Proxmox VE

Rules and facts the helper AI uses on a Proxmox VE host. Checked against the `proxmox` library source.
Tried on a real box: no.

## How to recognise it (from a scan)
- `/etc/pve` exists; `pveversion` answers; platform is Debian with a `-pve` kernel.
- Guests listed by `qm list` (VMs) and `pct list` (LXC containers).

## Where things live
| What | Where | Back up? |
| --- | --- | --- |
| Cluster-wide settings, guest configs, storage list | `/etc/pve/` (VMs `qemu-server/<id>.conf`, LXC `lxc/<id>.conf`, `storage.cfg`) | YES |
| Host network | `/etc/network/interfaces`, `/etc/hosts`, `/etc/resolv.conf` | YES |
| Backup job settings | `/etc/pve/jobs.cfg`, `/etc/vzdump.conf` | YES |
| Guest disks | storages in `storage.cfg` (local-lvm, ZFS `rpool/data`, ...) | through vzdump / Proxmox Backup Server |
| ISO images, templates | `local` storage (`/var/lib/vz/template`) | no: download again |

## Things to know
- `/etc/pve` is a cluster filesystem kept in `/var/lib/pve-cluster/config.db`. Copy the files, do not edit the database.
- Guest backups are made with vzdump (to a storage) or Proxmox Backup Server (free, self-hosted). Watch those jobs; do not replace them.
- Rebuild from dead = reinstall Proxmox, restore host files, re-add storages, restore guests from backups.
- Docker usually runs inside a VM or LXC, not on the host. Look there for apps.
- Read-only commands: `pveversion`, `qm list`, `pct list`, `pvesm status`, `zpool status`, `pvesh get /cluster/resources`.

## Never suggest
- Editing files under `/etc/pve` by hand unless the docs say so for that file.
- Removing a node, changing quorum (`pvecm`), destroying a storage, or deleting a guest or its disks.
- A paid subscription. The no-subscription repository is fine for a homelab.
- Opening the web UI (port 8006) or SSH to the internet.
