# Backup and sync tools

Tools people already use to copy big folders and shares: sync tools, versioned backup tools, and copy scripts.
Homelab Helper does not replace them. It finds them, reads what they already cover, and only asks about folders nothing covers.

## Keys

| Key | Meaning |
| --- | --- |
| `name` | the tool's name |
| `kind` | `sync` (keeps two places the same), `backup` (keeps versions), or `copy` (one-way copy, no versions) |
| `match` | words in a container's image name that mean this tool runs as a container |
| `plugin` | the platform add-on's name, when the tool is installed as one (the platform profile says where add-ons are) |
| `script-words` | words in a scheduled script that mean the script uses this tool |
| `reads` | file(s) inside its settings folder (or an absolute path) that list what it covers |
| `reads-kind` | how that file is read: one reader per file format (`*-xml`, `*-json`, `*-yaml`, named after the tool whose format it is), `script` (lines in a script), or `ask` (the owner is asked once) |
| `covers` | in plain words, what counts as covered |
| `ask` | the question for the owner when nothing can be read |
| `watch` | how the tool itself is (or later will be) watched |
| `max-age` | how old the newest copy in its destination may be before it counts as late (`8d`, `36h`) |
| `note` | anything worth knowing |
| `source`, `checked` | the official page, and when this file was last compared with it |

Passwords, repository keys and remote logins in these tools' files are never read.
