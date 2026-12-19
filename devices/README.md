# Device profiles

One folder per kind of device (switch, router, NAS...). Each holds a `profile.conf` and small shared scripts.
Homelab Helper offers a profile when it recognises the device, asks for the profile's variables, and runs
its scripts on a schedule with a read-only login.

Folders are named `<vendor>-<product family>`. A typical profile has:

| Script | What it does |
| --- | --- |
| `check.sh` | reports what matters for that device: up, alarms, a recent reboot, ports or links that should be up |
| `config-backup.sh` | keeps a copy of the device's configuration when it changes (devices that can show it read-only) |

## profile.conf keys

| Key | Meaning |
| --- | --- |
| `name`, `kind` | what the device is |
| `match` | words that suggest this profile (from a device name or what the look finds) |
| `access` | the read-only way in: `ssh-key`, `account`, `token` or `none` |
| `how-to` | the guide for making that read-only access |
| `vars` | the variables its scripts use |
| `example` | made-up example values (also used by CI) |
| `script` | `file \| what it does \| how often`, one line per script |
| `reads` | for routers and firewalls: what the network step can read, one line each: `networks and VLANs`, `firewall rules`, `port forwards` or `devices`, then `\|` and how (or "not readable") |
| `read-only` | how sure the read-only promise is: `enforced` (the device refuses changes), `partly` (some access could change things; the helper only reads), `none`, or `depends on the role`, then `\|` why |
| `keep`, `encrypt`, `restore` | what is kept, whether copies are encrypted, and how it comes back |
| `note`, `source`, `checked` | anything worth knowing, the official page, the date checked |

## Rules for every script (CI checks them)

1. **Variables only.** No hard-coded addresses, users, paths or keys. Missing variables stop the script with a plain message.
2. **Read-only on the device.** Only commands that show or read. Never configure, clear or restart anything.
3. **`DRY_RUN=1`** prints what it would do and touches nothing.
4. **Repeatable.** Running it twice gives the same result and no extra files.
5. **One line per result:** `ok|warn|fail <check> <message>`. Exit 0 when nothing failed, 1 when something did, 2 when a variable is wrong.
6. **Secrets stay in files.** A password or key is read from a file, never passed on a command line or printed.
7. Needs only `bash`, `ssh`, `curl` and `jq`.

To share a profile: copy a folder, change it, and open a pull request. Nothing from your own network in it.
