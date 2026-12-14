# Guide: plain Linux with Docker (Debian, Ubuntu, and similar)

Rules and facts the helper AI uses on a general Linux server running Docker. Checked against the `docker`
library source.
Tried on a real box: yes, on a made-up box in the helper's tests only.

## How to recognise it (from a scan)
- `/etc/os-release` names a normal distribution; none of the appliance markers (Unraid, Proxmox, TrueNAS, Synology).
- `docker ps` lists containers; often `docker compose ls` lists projects.

## Where things live
| What | Where | Back up? |
| --- | --- | --- |
| How each app is built | compose files (`docker compose ls` shows their folders) | YES: they are the rebuild recipe |
| App settings and data | bind-mounted folders, or named volumes under `/var/lib/docker/volumes` | YES |
| Secrets for apps | `.env` files next to compose files | YES, always encrypted |
| Host settings | `/etc` (fstab, network config, crontabs, systemd units, ssh config) | YES |
| Images and containers | `/var/lib/docker` | no: pulled again |

## Things to know
- If containers were started with `docker run` and no compose file, the run settings exist only inside Docker. Capture them (inspect) so they can be rebuilt.
- Named volumes are easy to forget; list them and say which container uses each.
- Read-only: `docker ps -a`, `docker inspect`, `docker compose ls`, `docker volume ls`, `systemctl list-timers`, `crontab -l`.

## Never suggest
- `docker system prune -a`, `docker volume prune`, or removing volumes.
- Exposing the Docker socket over TCP, or mounting it into containers that do not need it.
- Running everything as root "to fix permissions", or `chmod -R 777`.
- Opening SSH or app ports to the internet.
