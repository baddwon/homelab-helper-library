# Guide: everyday tools

## Use this for
Vaultwarden, Mealie, Syncthing, Krusader, Uptime Kuma and the Dell iDRAC fan controller.

## What it is
- **Vaultwarden** is the password vault. It is the most important thing to keep: the database, attachments,
  sends, the `rsa_key` files and `config.json`. Losing `rsa_key` logs everyone out. Copy the database only
  with the app stopped or with an SQLite backup. It is reached through the front door.
- **Mealie** is the recipe book and meal plans: things a person made, so everything is kept. It makes its own
  backups (Admin > Backups).
- **Syncthing** keeps folders the same between devices. It is sync, not backup: a delete spreads. Its
  `cert.pem` and `key.pem` are its identity; put them back before first start so it keeps the same device ID.
  Its API key can change anything; the helper only reads.
- **Krusader** is a file manager in the browser. Nothing to keep but its template.
- **Uptime Kuma** checks that sites answer. The helper is the main monitor; Uptime Kuma can be the owner's
  extra one. Its database holds notification tokens, so the copy is encrypted.
- **Dell iDRAC fan controller** sets a Dell server's fan speeds. Its iDRAC password is in its template.
  If it stops, the server's own fan control takes over: loud, not harmful.

## How to tell
- Images or names match the profiles in `containers/apps/`.
- Syncthing folders shared with other devices show up in the look as shared folders.

## When something is wrong: look first
1. Vaultwarden: does `/alive` answer? The helper checks it at the `urgent` level.
2. Syncthing: its own page shows each folder and device: up to date, syncing, or disconnected.
   The helper's `syncthing-status.sh` check reads the same.
3. Mealie: Admin > Backups shows the newest backup date.
4. Fans loud: is the fan controller running? `docker ps --filter name=fan`

## Never suggest
- Copying Vaultwarden's live database, or opening it to the internet without the front door.
- Treating Syncthing as a backup, or turning off file versioning where the owner turned it on.
- Sharing the iDRAC address or password, or giving the iDRAC account more rights.

## Sources
`containers/apps/vaultwarden.conf`, `mealie.conf`, `syncthing.conf`, `krusader.conf`, `uptime-kuma.conf`,
`idrac-fan-controller.conf` (sources inside each).
