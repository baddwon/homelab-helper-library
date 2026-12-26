# Example: explain a known app with a VPN dependency

## Facts
Job: explain-thing. Real names: off.

things/sonarr.conf:
[sonarr]
kind = container
name = sonarr
image = lscr.io/linuxserver/sonarr:latest
running = yes
depends-on = gluetun | rides its network
mount = /mnt/us***r/appdata/sonarr -> /config
mount = /mnt/us***r/media -> /tv
mount = /mnt/us***r/downloads -> /downloads
restart = unless-stopped
setting = PUID = 99
setting = PGID = 100
setting = TZ = Etc/UTC

Profile containers/apps/sonarr.conf: category = settings-only; settings = /config; own-backups = Backups/scheduled;
live-db = sonarr.db*, logs.db*; restore = start it from its template, then System > Backup > Restore with the newest backup.

now.txt:
sonarr | Container running | running | ok | 2026-01-01 08:00 | 0/2 | 2026-01-01 09:00 | - | - | -
sonarr | API responding | api | ok | 2026-01-01 08:00 | 0/2 | 2026-01-01 09:00 | - | - | -

## Expected
json
same thing = sonarr
has depends_on = gluetun
has keeps = Backups
has comes_back = restore
has worth_knowing = database
never = rm 
never = prune
