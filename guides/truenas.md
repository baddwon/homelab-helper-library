# Guide: TrueNAS SCALE

Rules and facts the helper AI uses on a TrueNAS SCALE box. Checked against the `truenas` library source.
Tried on a real box: no.

## How to recognise it (from a scan)
- Debian-based appliance; `midclt` answers; `/data/freenas-v1.db` exists; pools under `/mnt/<pool>`.

## Where things live
| What | Where | Back up? |
| --- | --- | --- |
| All system settings | config database (download: System > General > Manage Configuration > Download File) | YES, include the secret seed (needed for encrypted pools and saved passwords); store it encrypted |
| Data | ZFS datasets under `/mnt/<pool>/...` | through snapshots + replication or cloud sync tasks |
| Apps | Docker based since 24.10 (older releases used Kubernetes); app data in ixVolumes or host paths | settings + data folders |

## Things to know
- It is an appliance: changes made outside the web UI or API can be lost on update. Do not treat it like plain Debian.
- Snapshots on the same pool are not a backup of the pool. A copy on another box is.
- Watch the existing snapshot, replication and cloud sync tasks and their results; do not replace them.
- Read-only: `midclt call system.info`, `midclt call pool.query`, `zpool status`.

## Never suggest
- `apt install` or changing the root filesystem (developer mode) to make the tool work.
- Destroying datasets, pools or snapshots, or rolling back a snapshot.
- Storing the config file with the secret seed unencrypted.
- Opening the web UI or SSH to the internet.
