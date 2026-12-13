# Access for apps

Most apps need no access at all: their settings are files in their appdata folder (backed up as files),
and most have a health page that needs no login. A key is only needed for the deeper checks (the app's
own health list, connection state).

Most homelab apps have ONE API key, and it gives full control of the app; there is no read-only key.
When appdata is mapped read-only, Homelab Helper finds the key in the app's own config file and asks you
once before using it. It only reads with it.

| App | No-key check | Key found in (appdata) | Where the key is in the app | What the key allows |
| --- | --- | --- | --- | --- |
| Sonarr, Radarr, Lidarr, Prowlarr | `/ping` | `config.xml`, `<ApiKey>` | Settings > General > Security > API Key | full control of that app |
| Plex | `/identity` | not used (it is your account token) | see below (X-Plex-Token) | your whole Plex account |
| Tautulli | `/status` | `config.ini`, `api_key` | Settings > Web Interface > API: tick **Enable API**, copy **API key** | full control of Tautulli |
| Syncthing | `/rest/noauth/health` | `config.xml`, `<gui><apikey>` | Actions > Settings > GUI > API Key | full control of Syncthing (it is an admin key) |

## Plex

Plex's own guide gives a token that is "valid temporarily": sign in to Plex Web, open a library item,
**Get Info > View XML**, and copy the `X-Plex-Token` value from the address bar. That token acts as your
account, so Homelab Helper only asks for it if you turn on the optional library check. To cancel every token,
change your Plex password and tick "sign out connected devices".

## Sources
- Syncthing REST API (key and `/rest/noauth/health`) - https://docs.syncthing.net/dev/rest.html
- Plex, Finding an authentication token - https://support.plex.tv/articles/204059436-finding-an-authentication-token-x-plex-token/
- Tautulli settings page source (Enable API, API key) - https://github.com/Tautulli/Tautulli/blob/master/data/interfaces/default/settings.html
- Sonarr/Radarr/Lidarr/Prowlarr: the key location is the apps' own settings page; the Servarr wiki settings pages do not describe it yet - https://wiki.servarr.com/sonarr/settings
