# Profiles (Profile library): notes

Owner: **Profile library**. This file is that part's memory: what it holds, what each key means, what has been
learned, what is left. Keep it short and current. It is public, so no real names, addresses, domains, usernames
or time zone (rule H2). The rules and the file owners are in the helper's `RULES.md` and `FORMATS.md`.

## Scope
A profile holds the public answers about one kind of thing, so the helper's code stays the same for all of them.
- P2: the same questions for everything. P12: brand names live only in profiles, never in the code.
- P3: only public knowledge, each with its `source`. Nothing from anyone's own server.
- P4: a profile is a starting choice. The owner's choice always wins, and an update never overwrites it.
- H3: only current, clean work here.

| Mine | Not mine: ask its owner |
| --- | --- |
| `containers/` (`apps/`, `publishers/`, `generic.conf`) | `containers/checks/*.sh`, `devices/*/check.sh`: Monitoring |
| `platform/` (`*.conf`, `unraid/stock/`) | `devices/*/config-backup.sh`, `host/`: Backups and restore |
| `devices/*/profile.conf` | `tools/`: Third-party integrations |
| `hardware/` (`servers/`, `boards/`) | `collect/`: Discovery and Setup. `ai/`: Local AI |
| `.github/check-containers.sh`, `check-platforms.sh`, `check-devices.sh`, `check-hardware.sh` | the workflow itself: Build and release |

**A new key:** the part that will read it asks here, with its name, values and one example. The same change then
adds it to the folder's README, to the check script's known keys, to the profiles, and to the list below.

## What each key means
The full wording is in each folder's `README.md`. (new) = on the combined test branch, not on main yet.
Every profile has `name`, `source` (the official page) and `checked` (when someone last compared them); `note`
is anything else worth knowing.

**Containers** (the look reads them; the setup page, backups and rebuild use what it found)
- Which app: `match` (words in the image name), `publisher` (image prefixes, publishers only), `what`, `needs`
  (what it works with), `group` (new: heading on the setup page).
- What to keep: `category` (`keep-all`, `settings-only`, `rebuild-only`, `skip`), `settings` (its folder, default
  `/config`), `skip` (names not worth copying), `data` (its other own folders), `other-folders` (`access-only` =
  the rest is not its data), `encrypt`, `restore` (how it comes back).
- Databases: `live-db` (never copy while running), `own-backups` and `own-backups-when` (the app's own backups),
  `database` (new: who backs it up: `app`, `app-when-set`, `rebuilds`, `decide`), `database-how` (new: why, or
  what the owner can do).
- What to watch: `watch` (`off`, `up`, `service`), `health` (in words), `check` (one line per test), `port`,
  `key-file` (where the app keeps its API key), `key-power` (what that key could do if it leaked), `outside`
  (new: a safe test from another server, or `none` and why; missing = not known yet).

**Platforms** (the look, except where noted)
- Knowing it: `recognise`, `order`, `fact`, `folder`, `install`, `gateway`.
- Paths: `same-place`, `appdata-guess`, `data-folders`, `share-depth`, `shares-root`, `template`.
- What runs there: `scripts`, `addons`, `addon-word`, `notify-agents`, `vms`.
- Full look: `collect` (scripts, in order), `deep` (new: the slower ones, only when the owner asks), `stock`
  (folder of fresh-install baselines), `history-skip` (`<area>:<field>` that changes all the time, kept out of the
  change history).
- Backups: `system-keep` (settings needed for a rebuild), and read by Backups: `system-skip`, `remote-folders`,
  `templates-saved` (all new). `backup-default` is only information: no code reads it.
- Stock baselines, built by `.github/make-unraid-stock.sh`, never by hand: `version`, `known-file`, `go-line`,
  `stock-plugin`.

**Devices**
- `kind`, `match`, `access` (`ssh-key`, `account`, `token`, `none`), `how-to` (its guide), `read-only` (how sure
  that promise is, and why), `reads` (what a router can show).
- `script` (file, what it does, how often), `vars` (what the scripts need), `example` (made-up values for CI).
- `keep`, `encrypt`, `restore`: as for containers.

**Hardware**
- Matching: `match-vendor`, `match-name`. `board` points a server at its file in `boards/`.
- Facts sit at the top; `[variant-*]`, `[slot-*]` and `[onboard-*]` sections hold layouts, slots and fixed parts.

## Tests
`bash .github/check-containers.sh`, and the same for `platforms`, `devices` and `hardware`. No network needed.
Run them here before a push, and push rarely.

## Learned
- The makers' own PDFs are the reliable source for slots and bays; a summary of a web page can drop table rows.
- Older HPE servers may call themselves HP or HPE. Both need seeing on a real machine.
- "Not known yet" is a real answer: leave a key out rather than guess.

## To do
- [ ] READMEs: add rows for `key-power` (containers) and `collect`, `deep`, `stock`, `history-skip` (platform).
- [ ] Ask Backups which `database = decide` wording for Vaultwarden is right: two branches differ.
- [ ] Fill in `outside` for the apps that don't have it (14 of 30).
- [ ] Hardware: all 13 files still say `checked = not yet`. Confirm on real machines, add boards the look reports.
- [ ] Stock baselines: compare each with a fresh install.
- [ ] Proposed, not agreed, so not built: `custom-backup` (names a ready-made backup job, never a command).
