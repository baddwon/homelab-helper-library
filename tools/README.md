# Backup and sync tools

Tools people already use to copy big folders and shares: Syncthing, Duplicati, Kopia, Backrest, Borgmatic, rsync scripts and so on.
Homelab Helper does not replace them. It finds them, reads what they already cover, and only asks about folders nothing covers.

## Keys

| Key | Meaning |
| --- | --- |
| `name` | the tool's name |
| `kind` | `sync` (keeps two places the same), `backup` (keeps versions), or `copy` (one-way copy, no versions) |
| `match` | words in a container's image name that mean this tool runs as a container |
| `plugin` | the Unraid plugin name (`<name>.plg`) |
| `script-words` | words in a User Script that mean the script uses this tool |
| `reads` | file(s) inside its settings folder (or an absolute path) that list what it covers |
| `reads-kind` | how that file is read: `syncthing-xml`, `backrest-json`, `borgmatic-yaml`, `duplicacy-json`, `appdata-backup-json`, `script` (lines in a script), or `ask` (the owner is asked once) |
| `covers` | in plain words, what counts as covered |
| `ask` | the question for the owner when nothing can be read |
| `watch` | how the tool itself is (or later will be) watched |
| `note` | anything worth knowing |
| `source`, `checked` | the official page, and when this file was last compared with it |

Passwords, repository keys and remote logins in these tools' files are never read.
