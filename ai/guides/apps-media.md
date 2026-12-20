# Guide: media apps

## Use this for
Plex, Jellyfin, Tautulli, Overseerr or Jellyseerr, Pulsarr, Sonarr, Radarr, Lidarr, Readarr, Prowlarr,
FlareSolverr, qBittorrent, Unpackerr and Gluetun, and how they work together.

## What it is
These apps form a chain. When one breaks, the ones after it stop too, so find the first broken link.

1. **Requests**: Overseerr or Jellyseerr (people ask for a film or show) and Pulsarr (adds watchlist items)
   pass requests to Sonarr (TV), Radarr (films), Lidarr (music) or Readarr (books), the "*arr" apps.
2. **Searching**: the *arr apps ask Prowlarr, which looks after the indexer sites (where downloads are listed).
   FlareSolverr helps Prowlarr past Cloudflare checks on some sites.
3. **Downloading**: the *arr apps send the download to qBittorrent. qBittorrent often sends its traffic
   through Gluetun, a VPN tunnel container: it uses Gluetun's network, so if Gluetun is down, qBittorrent
   (and anything else on that network) cannot reach the internet or be reached.
4. **Unpacking**: Unpackerr unpacks downloaded archives so the *arr apps can import them.
5. **Importing**: the *arr apps move or link the finished files into the media library folders.
6. **Watching**: Plex or Jellyfin show the library to your devices. Tautulli keeps Plex's watch history.

Facts for safe keeping (each app's profile has the details):
- The *arr apps make their own scheduled backups in `Backups/scheduled` inside their settings folder
  (every 7 days by default). Restore is from that backup: System > Backup > Restore.
- Every app here keeps a database file. Never copy it live; use the app's own backup or stop the app first.
- The *arr API keys can change settings (there is no read-only key). The helper only reads them from the
  app's `config.xml` and only sends read requests.
- Plex and Jellyfin metadata is big but slow to fetch again, so it is kept. *arr posters (`MediaCover`) are
  downloaded again, so they are skipped.
- The media and downloads folders are shared folders. The owner decides about those, not the AI.

## How to tell
- Image or container names match the profiles in `containers/apps/` (sonarr, radarr, prowlarr, plex...).
- A container whose network is "container:gluetun" (or another container) rides on that container's network.
- Folder links: the same downloads folder mounted in qBittorrent, Unpackerr and the *arr apps.

## When something is wrong: look first
1. Find the first broken link in the chain above with the helper's checks (`now.txt`).
2. In the *arr app: System > Status and System > Health list its own problems in plain words.
   The helper's `arr-health.sh` check reads the same list.
3. Downloads stuck: is Gluetun up and connected? `docker logs --tail 50 gluetun`.
   Is qBittorrent on Gluetun's network? `docker inspect -f '{{.HostConfig.NetworkMode}}' qbittorrent`
4. Imports failing: do the *arr app and the download client see the downloads folder at the same path
   inside each container? Compare `docker inspect -f '{{json .Mounts}}' <app>` for both.
5. Indexers failing: Prowlarr > Indexers shows which ones; Cloudflare errors point at FlareSolverr.

## Never suggest
- Deleting a database, `logs.db` or the Backups folder to "fix" an app.
- Taking qBittorrent off the VPN, or opening its port on the router.
- Turning off authentication on any of these apps, or putting them on the internet without the front door.

## Sources
`containers/apps/` profiles for each app (sources inside each); https://wiki.servarr.com.
