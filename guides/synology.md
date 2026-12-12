# Guide: Synology DSM

Rules and facts the helper AI uses on a Synology NAS. Checked against Synology's own documentation where
possible; tested = no (please report what you see).

## How to recognise it (from a scan)
- `/etc/synoinfo.conf` or `/etc.defaults/VERSION` exists; shared folders at `/volume1/<share>`.

## Where things live
| What | Where | Back up? |
| --- | --- | --- |
| System settings | configuration backup (Control Panel > Update & Restore > Configuration Backup, a `.dss` file) | YES |
| Shared folders | `/volumeN/<share>` | through Hyper Backup / Snapshot Replication |
| Containers | Container Manager (DSM 7.2+, older: Docker package); projects and data usually in a `docker` share | settings + data folders |

## Things to know
- Hyper Backup and Snapshot Replication are Synology's own free tools: watch their results, do not replace them.
- Snapshots on the same volume are not a copy on another box.
- The OS is an appliance: changes outside the web UI can be lost on update.

## Never suggest
- Installing packages over SSH or changing the root filesystem.
- Deleting volumes, storage pools or snapshots.
- Opening DSM (5000/5001), SSH, or QuickConnect-style remote access when the owner did not ask for it.
