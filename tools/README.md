# Tools already in the homelab

Tools people already use. Homelab Helper does not replace them: it finds them, reads what they already cover,
and fills only the gaps (rules G5 and U1 in the helper's RULES.md).

- **Backup and sync tools** (`sync`, `backup`, `copy`): the look reads which folders they cover.
- **Other tools** (`update`, `monitor`, `notify`, `proxy`, `tunnel`, `vpn`, `ddns`): detection only for now. The
  look says the tool is there; `proxy` and `tunnel` profiles also say where the public names are written. Anything
  that would talk to a tool's API or add a program to the helper is an integration: it is listed under `watch`
  as "proposed" and waits for the owner's OK (B2).

## Keys

| Key | Meaning |
| --- | --- |
| `name` | the tool's name |
| `kind` | `sync` (keeps two places the same), `backup` (keeps versions), `copy` (one-way copy, no versions), `update` (finds or applies updates), `monitor`, `notify` (a place alerts can go), `proxy` (reverse proxy), `tunnel` (publishes without an open port), `vpn` (a way in for people), `ddns` (keeps a public name pointing home) |
| `match` | words in a container's image name that mean this tool runs as a container |
| `plugin` | the platform add-on's name, when the tool is installed as one (the platform profile says where add-ons are) |
| `script-words` | words in a scheduled script that mean the script uses this tool |
| `reads` | file(s) inside its settings folder (or an absolute path) that list what it covers |
| `reads-kind` | `none` for detection-only profiles; otherwise how that file is read: one reader per file format (`*-xml`, `*-json`, `*-yaml`, named after the tool whose format it is), `script` (lines in a script), or `ask` (the owner is asked once) |
| `covers` | in plain words, what counts as covered |
| `ask` | the question for the owner when nothing can be read |
| `watch` | how the tool itself is (or later will be) watched |
| `max-age` | how old the newest copy in its destination may be before it counts as late (`8d`, `36h`) |
| `note` | anything worth knowing |
| `never-read` | files, folders or settings the helper must never open, because they hold keys, tokens or passwords |
| `names-from` | `proxy` and `tunnel` only: where the public names are written, and which line says the container behind each |
| `way-in` | `yes` when the tool lets people or traffic in from the internet (rule S3) |
| `source`, `checked` | the official page, and when this file was last compared with it ("not yet" until someone does) |

Passwords, repository keys and remote logins in these tools' files are never read.
