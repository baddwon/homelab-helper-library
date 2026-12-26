# Container defaults

Each file answers the helper's seven questions for one app: what are you (`name`, `what`), what do we need
to do (`category`, `watch`), where does it store stuff (`settings`, `data`, `own-backups`, `skip`), what does it
do and work with (`what`, `needs`), how can we check it (`check`), how can we rebuild it and what is needed
(`restore`, `needs`, `encrypt`, `live-db`), and how do we make sure it is running (`check`, run by the helper).

How Homelab Helper treats a container it recognises: what is worth keeping, what the app already backs up
itself, what must never be copied while it runs, and how it comes back.

The helper matches each container's image to a file here. It looks for an app file first, then a publisher
file, then `generic.conf`. That match picks the container's starting **category**. The owner can change it
on the setup page, and the owner's choice always wins. Updates to these files never overwrite it.

The image carries a copy of this folder, so the first start works without the internet.

## Categories

| Category | What is kept | For |
| --- | --- | --- |
| `keep-all` | template, settings folder, and the app's own data folder | things you cannot get back: password vaults, recipe books, home automation |
| `settings-only` | template and settings folder; the app's own database backups where it makes them | most containers |
| `rebuild-only` | template only; the container is made again from it | tools with nothing worth keeping |
| `skip` | nothing | tests and leftovers |

## Watch

Each container also gets a starting watch choice:

| Watch | What is checked |
| --- | --- |
| `off` | nothing |
| `up` | the container is running and not restarting over and over (read from Docker's own folder, no login) |
| `service` | `up`, plus the app's own health (the `health` key says how), with no login or a key it already keeps in a file |

Scripts are watched by their last run: did it run on time, and did it finish without an error.

Folders that several containers share (media, downloads, a sync folder) are not decided here. The setup page
lists each of them once.

## Files

```
containers/
  generic.conf              # used when nothing else matches
  publishers/<name>.conf    # how one image publisher lays things out (linuxserver, binhex, hotio)
  apps/<name>.conf          # one app, any publisher
  AI-RULES.md               # how the helper's AI sorts a container or script with no file here
```

## Keys (one `key = value` per line, `#` starts a note)

| Key | Meaning |
| --- | --- |
| `name` | the app's name as people know it |
| `what` | one plain line: what it does ("finds and downloads TV shows") |
| `needs` | what it works with: `<role>: <app>, <app>; <role>: ...` (any one app per role is enough). The helper marks the ones running on this server, so the rebuild order and the recovery doc know what comes back first. |
| `match` | words found in the image name (comma separated). The longest matching word wins. |
| `publisher` | publishers only: image prefixes, e.g. `lscr.io/linuxserver/, linuxserver/` |
| `category` | the starting category (see above) |
| `group` | what kind of app it is, so the setup page can group containers: media, media management, downloads, indexers, requests, network, home automation, home, files, monitoring, security, ai, tools. Containers with no profile go under "Other" |
| `watch` | the starting watch choice: `off`, `up` (is it running) or `service` (is the app itself healthy) |
| `health` | for `service`: what is checked, in plain words |
| `outside` | a safe test from outside (no login, changes nothing) that another server may run when the app is reachable from the internet: `web <path> <code range> \| why`, or `none \| why not`. Missing = not known yet. Multi-server offers only these on "What do you want tested?" |
| `settings` | the folder inside the container that holds its settings. Default `/config`. |
| `skip` | inside the settings folder: names not worth copying (logs, caches, thumbnails), comma separated, `*` allowed |
| `own-backups` | inside the settings folder: where the app writes its own backups |
| `own-backups-when` | when the app makes them (e.g. `every 7 days`, `only when you click Backup`) |
| `live-db` | database files that must never be copied while the app runs, comma separated, `*` allowed |
| `database` | who backs that database up: `app` (the app does, by itself: the helper leaves the database alone and checks that those backups are recent and leave the server), `app-when-set` (it can, once the owner switches it on or asks for one), `rebuilds` (the app makes the database again by itself), `decide` (no way agreed yet: shown as a gap). Needed whenever there is a `live-db`. The owner can pick another way for each container |
| `database-how` | one line: what the owner can do, or what is lost without that database |
| `encrypt` | `always` when the settings hold passwords, keys or tokens in plain text |
| `restore` | how it comes back, in plain words |
| `data` | other folders inside the container that are its own data (e.g. `/var/lib/crowdsec/data`), comma separated; kept with it like the settings folder |
| `check` | one line per thing watched: `<plain name> \| <how>`. How: `running` (container up, not restarting over and over), `http <path> [port=N]` (a no-login page answers), `api <path> [port=N] key=<file>:<field>` (read-only call with the key the app keeps in that file in its settings folder; `{key}` in the path puts it there, otherwise it is sent as the `X-Api-Key` header), `script <file>.sh [option=value ...]` (a script from `containers/checks/`; its options reach it as `HH_OPTIONS`), `newest <folder> max-age=<time>` (the newest file there is young enough). The port is the profile's `port` unless given. Any kind may end with how it is watched, for the app as most people run it: `every=<time>` (how often, e.g. `10m`), `confirm=<n>` (failed reads in a row before an alert, default 2), `level=urgent|problem|notice` (default problem; backup age checks default to urgent) and `startup=<time>` (quiet time after the container starts, default 5m). The server's own `/config/checks/timing.conf` and the owner's choices win over these. An optional third part, `\| <exactly what it checks>`, is the hover text on the setup page; without it the helper writes one from the check itself. |
| `other-folders` | `access-only` when the other folders it maps only let it reach files (a file manager, a sync tool), so they are not its data and are not asked about under it |
| `key-file`, `port` | where the app keeps its API key (a file in the settings folder), and its usual port |
| `note` | anything else worth knowing, one line |
| `source` | the official page these facts come from |
| `checked` | the date someone last compared this file with that page |

## Check scripts (`containers/checks/`)

A profile's `check = <name> | script <file>.sh` runs a script from `containers/checks/`, for what a single page
or API call can't tell (a sync tool: every folder and every device it syncs with). Same rules as device scripts: read-only (GET
requests only), settings from variables, any key read from a file, `DRY_RUN=1` shows what it would do, one
`ok|warn|fail <check> <message>` line per result, exit 0 (all fine), 1 (something failed) or 2 (it could not
run: then say why on a `cant <check> <message>` line, which the helper shows as "can't check", not as a failure).
The helper gives every check script `URL` (the container's address and the profile's port, or the owner's web
address for it, which may be https and end in a path) and, when the
profile names a key file, `KEY_FILE` (that file in the settings folder). Your own scripts in `/config/checks/`
get the same, plus `HH_NAME`, `HH_ADDRESS`, `HH_PORT`, `HH_URL` (the owner's web address for it, empty when none), `HH_APPDATA` (its settings folder, read-only) and `HH_KEY_FILE`. Optional first lines `# every = 10m` and `# time-limit = 60s` set its pace (default 5 minutes) and how long it may run (default 30 seconds). `# needs-key = yes` marks a script that needs a key the owner adds on the setup page: until one is added it doesn't run and shows "no key added yet", never as an alert; the key reaches it on standard input only. A check that learns what is normal also gets `STATE_DIR`, a folder only it writes to
(`/config/state/<row>-<check>/`), where it keeps what it learned as plain JSON.

## How the helper talks to each container

Plainest way first: `running` needs nothing (Docker's own folder, read-only); `http` needs nothing (a page with
no login); `api` uses the key the app already keeps in its settings folder, so there is nothing to set up, and
`key-power` says in plain words what that key could do if it leaked (most apps have no read-only key, so the
helper only ever reads with it).

## Folders outside the settings folder

The helper sorts every other folder a container maps:

- **Its own folder**: named after the container or app, mapped to a `backup`/`backups` path inside it, or where the app writes its own backups. It goes with the container (kept when Keep is *Keep it all* or *Settings only*) and is not asked about again.
- **Access only**: the profile says `other-folders = access-only`. Not the container's data.
- **Shared data** (media, downloads, sync folders): listed once under "Folders containers share", with a first guess.

## Adding one (pull request)

1. Facts from the app's own documentation only, with `source` and `checked` filled in.
2. Nothing from your own setup: no names, addresses or paths of yours.
3. When unsure, pick the safer category (`settings-only` over `rebuild-only`).
