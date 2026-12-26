# Guide: backup ideas

## Use this for
Backups, gaps, "am I safe if this disk dies", or explaining what the owner's backup tool already covers.

## What it is
The helper does not decide how anyone backs up. It finds what the owner already does, shows what is not
covered, and makes sure there is enough to rebuild. Name the tool the look found and speak in its words.

The main ideas, each a different kind of safety:

| Idea | Protects against | Not enough on its own because |
| --- | --- | --- |
| **3-2-1**: 3 copies, on 2 kinds of storage, 1 in another building | most losses | it is a goal, not a tool |
| **Parity / RAID** | one disk dying | a delete, ransomware or a fire hits every disk at once |
| **Sync** (Syncthing, Resilio) | a device dying | a delete or a bad edit is copied straight away |
| **Versions** (keep older copies) | deletes, bad edits, ransomware found later | needs space and a keep rule |
| **Settings only** (templates + settings folders) | losing the app setup | not the media or documents |
| **Full** (settings + data) | losing everything on a share | big; needs somewhere big |
| **App's own backup** (Sonarr, Home Assistant, Plex) | a broken database | kept on the same disk unless copied out |
| **Database dump** | copying a database while it runs (which can break it) | must be copied out too |
| **Flash / system image** (Unraid USB flash) | losing the server's own settings | small and critical; easy to forget |
| **Offsite** (another server, a friend, a drive kept elsewhere) | fire, theft, flood | slower to restore |
| **Can't be changed** (immutable, append-only) | ransomware that deletes backups | needs a tool that supports it |

What a rebuild needs, at the least: the server's own settings (on Unraid the flash drive), each container's
template, each app's settings folder (copied safely), the secrets, and a written order to bring things back.

## How to tell
- The look lists backup and sync tools it found (the library's `tools/` profiles) and which folders each covers.
- A thing with no tool covering its settings folder is a gap. A database with no safe copy is a gap.
- Copies only on the same server mean no offsite copy. Sync with no versions means no protection from deletes.
- The thing's profile says whether the app makes its own backups (`own-backups`) and where.

## When something is wrong: look first
1. When did the backup tool last finish without an error? Read its own log or status page.
2. Is the newest copy where it should be, and the right size? List the destination folder.
3. Has anyone ever tried a restore? A backup never restored is a hope, not a backup. Suggest a test restore
   of one small thing to a new folder.

## Never suggest
- Deleting old backups to free space. Suggest a keep rule the owner chooses in their own tool.
- Replacing a backup tool that works. Fill the gap next to it.
- Copying a live database file. Use the app's own backup, a dump, or copy with the app stopped.
- Turning off encryption on a backup, or putting a backup somewhere public.

## Sources
The `tools/` and `containers/apps/` profiles in this library; `guides/unraid.md`.
