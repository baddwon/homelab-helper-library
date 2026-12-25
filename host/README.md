# hh-host: jobs the server runs itself

Homelab Helper runs in a container with no way to run anything on your server, and that stays so. A few things only the
server can do, though. `hh-host` is one script you install there yourself. It holds a short menu of fixed jobs, all off
until you allow them one by one.

| Job | What it does |
| --- | --- |
| `vaultwarden-backup` | asks Vaultwarden for a clean copy of its own database, while it keeps running, and keeps the newest few in `db-copies` in its data folder |
| `vaultwarden-readable-export` | for the worst case: a list of every login that opens with one of your recovery keys, **without** Vaultwarden or Bitwarden. Always locked with `age` |

## What the helper can and can't do with it

- It can ask for a time, how many copies to keep, which container, and "run now". Those are values in a text file; the
  script refuses anything else. Never more than 4 runs a day.
- It can't add a command, switch a job on or off, or change the script. Someone who breaks into the helper can't either.
- Install commands come from this page only. If the helper's own page ever shows you one, don't run it.

## Install

On the server, as root, one at a time:

```bash
curl -fsSL -o /tmp/hh-host.sh https://raw.githubusercontent.com/baddwon/homelab-helper-library/main/host/hh-host.sh
```
```bash
echo "b6b922ae918cad793f1c52012a1bb755c6416f3e85c9bc0aa41f00ae597614a4  /tmp/hh-host.sh" | sha256sum -c
```

It must say `OK`. Then:

```bash
bash /tmp/hh-host.sh install
```

It shows what it adds and asks before it does anything. No job is on yet.

Let the helper see how the jobs went: add one read-only folder to its container. On Unraid,
`/var/local/homelab-helper/results` as `/host/jobs`; on other Linux, `/var/lib/homelab-helper/results` as `/host/jobs`.

## Switch a job on

```bash
hh-host allow vaultwarden-backup
```
```bash
hh-host run vaultwarden-backup
```
```bash
hh-host try vaultwarden-backup
```

`try` starts a second Vaultwarden from the newest copy, with no network, checks that it works, and removes it again.

The readable list asks which recovery keys may open it and for your Vaultwarden login, once:

```bash
hh-host allow vaultwarden-readable-export
```

Know this before you say yes: whoever has one of those files **and** one of its keys can read every password in it. The
master password is saved locked on the server with its key in another folder, so someone with full control of the
server could get into the vault. With two-step login on, it also needs your API key.

## Afterwards

| Command | What it does |
| --- | --- |
| `hh-host status` | what is on, and how the last runs went |
| `hh-host update` | shows what changed in a newer version, line by line, and asks. A job whose commands changed is off until you allow it again |
| `hh-host undo` | goes back to the version before |
| `hh-host stop <job>` | switches a job off. For the readable list it also deletes the saved login |
| `hh-host remove` | takes the script, its timer and its folders away. The copies stay |

## What it adds to the server

| | Unraid | other Linux |
| --- | --- | --- |
| the script, what you allowed | `/boot/config/homelab-helper/` | `/etc/homelab-helper/` |
| a timer, every 5 minutes | `/boot/config/plugins/dynamix/homelab-helper.cron` | `/etc/cron.d/homelab-helper` |
| how the jobs went | `/var/local/homelab-helper/` | `/var/lib/homelab-helper/` |
| the command | `/usr/local/sbin/hh-host` | the same |
| the key to the saved login (readable list only) | `/mnt/user/system/homelab-helper-host/` | `/root/.homelab-helper-host/` |

## Tests

Only on a throwaway machine with Docker: `HH_THROWAWAY=yes bash host/test-hh-host.sh` and `test-hh-host-export.sh`. They
install it on a made-up server, use a real Vaultwarden with a made-up account, and try to break in.
