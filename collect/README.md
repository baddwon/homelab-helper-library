# Collectors: the read-only scripts behind the helper's look

The helper finds out what a server is made of and how it is set up by running these short scripts. They are
public so anyone can read exactly what runs. What they find on a server stays private on that server.

## How they run
- The platform profile (`platform/<system>.conf`) lists them on its `collect =` lines, in order.
- Its `deep =` lines list the deep look's scripts (in `deep/` folders): slower, still read-only, run only when the owner
  says the normal look missed something. Two need a tick box first: `DEEP_SHARES=yes` (walk the array shares, can
  wake sleeping disks) and `DEEP_PROCESSES=yes` (the server's program list, needs `--pid=host`). `unraid/deep/cron`
  needs the two optional cron mounts.
- The helper runs each one inside its own container, as root with no extra rights, against read-only host folders.
  Each starts with an empty environment holding only: `HOST` (the host folders, `/host`), `SYS` (`/sys`),
  `PROC` (`/proc`), `COLLECT` (this folder), `STOCK` (the platform's stock baselines), `DMI` (the host's DMI tables,
  only if the owner added that optional mount) and `HH_LOOK` (the helper's own reader for those tables).
- A script prints plain lines to standard output: `[section]` and `key = value`. Nothing else.
- The helper hides any stored secret in that output (`hh-secret scrub`), saves it as one file per script in a dated
  run folder, notes each script's sha256 in `run.log`, and compares the run with the last one for the history log.

## Rules for every collector
1. Read only. No writing to files, no deleting, no starting or stopping anything, no network. `.github/check-collect.sh`
   refuses the commands that could, and runs every script against a made-up host to prove nothing there changed.
2. Print chosen fields, never whole files. A setting's value is printed only when it does not look secret (a name
   with KEY, TOKEN, PASS and the like, a login inside an address, or a long code shows as "(value hidden)"); a
   rebuild needs the plain ones, such as PUID or TZ. Never open password, shadow, key, WireGuard or licence files:
   list their names at most.
3. Serial numbers, UUIDs and asset tags are never printed. A disk's id appears only as a short one-way fingerprint.
4. Values that change on their own (temperatures, uptime, free space) are left out: they would fill the history.
5. A header says what it reads (`# Reads:`) and when it was last checked against a real system (`Checked on:`).
6. Plain POSIX `sh` with `awk`, `sed`, `grep`, `jq` and the like, loading `lib.sh` for shared helpers.

## Folders
- `linux/`: works on any Linux (hardware, kernel).
- `unraid/`: Unraid (OS version, stock differences, storage, shares, containers, VMs, networking, plugins,
  scheduled jobs, users, services).

## Stock baselines
`platform/unraid/stock/<version>.conf` says what a fresh install of that release has. `.github/make-unraid-stock.sh`
builds them from Unraid's public source. Until someone runs the collectors on a fresh install, each says
`checked = from Unraid's source, not yet checked on a fresh install`, and the helper shows that next to every
difference it finds with one. A server on a release with no baseline is compared with the nearest older one, and
every difference is marked as a guess.
