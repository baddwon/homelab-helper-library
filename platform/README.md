# Platforms

Two kinds of file per platform:

- `<name>.source`: where that platform's official documentation lives (pulled for the AI to read).
- `<name>.conf`: the **platform profile**. It tells the helper's read-only look where this platform keeps
  things, so the same look works on every platform. A new platform is one new profile.

The helper tries profiles in `order` (lowest first) and uses the first one whose `recognise` files exist.
The owner can name the platform in `helper.conf` (`PLATFORM=`), and that always wins.

## Keys (`key = value`, `#` starts a note; keys marked * may repeat)

| Key | Meaning |
| --- | --- |
| `name`, `order` | shown name; the order profiles are tried in |
| `recognise` | files (under `/host`) that only this platform has, comma separated; any one is enough |
| `fact` * | `<label> \| <reader> <file> [key]`: a fact for the summary. Readers: `ini` (`KEY="value"` lines), `file` (first line). First one found per label wins. `name` becomes the server name. |
| `folder` * | `<path under /host> \| what it gives`: shown in "what I can see" |
| `same-place` | `<regex> -> <replacement>`: two paths that are the same folder (for example one share seen through a pool and through a combined view) |
| `appdata-guess` | host folders that are the app data folder when the template did not say (`*` allowed) |
| `data-folders` | host folders that hold data (comma separated), or `any` (everything except the system's own) |
| `share-depth` | a host path this many levels deep or less is a whole share or pool, never one container's own |
| `shares-root` | the host folder the optional `/host/shares` view shows |
| `template` | where a container's template lives (`{name}` = container name), or `compose-label` (read from Compose's labels) |
| `scripts` * | `<reader> <path>`: scheduled scripts. Readers: `user-scripts` (a folder per script, holding `script` and a `name` file), `cron-system` (lines with a user field: /etc/crontab, /etc/cron.d), `cron-user` (per-user crontabs), `systemd-timers` (`.timer` + `.service` files) |
| `addons`, `addon-word` | add-on files (`*` = the add-on's name), and what the platform calls them |
| `notify-agents` | folder holding the platform's own notification senders that are turned on, one file per service (`<Service>.sh`); only file names are read |
| `vms` | `<reader> <settings folder> <run folder> <settings folder on the host>`: virtual machines. Reader: `libvirt` (one XML file per VM; only name, CPUs, memory, disks and passed-through devices are read; `<name>.pid` in the run folder while it runs) |
| `gateway` | `<reader> <file> <key>`: the router's address |
| `system-keep` | `<path> \| what it is`: the platform's own settings to keep for a rebuild |
| `templates-saved` | `<name> \| <folder>`, one line per folder: where every saved container template is, also of containers that are not installed now. The helper keeps an encrypted copy of each folder when no other tool has it |
| `system-skip` | `<path> \| names`: what the helper leaves out of its copy of that `system-keep` folder, because the platform's own installer brings it back (comma separated, `*` allowed) |
| `remote-folders` | folders where the platform mounts other machines: a backup copy that lands there has left this server |
| `backup-default` | the usual Backup folder for the install template |
| `install` | how the helper is installed on this platform |
| `source`, `checked` | the official page these facts come from, and when someone last compared them |
