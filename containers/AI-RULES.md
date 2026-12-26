# AI rules: sorting a container or script with no defaults file

These rules are for the helper's AI when the owner presses **Ask AI** on a container or a script that no file
in `containers/` matches, or whose match looks wrong. The AI proposes. The helper checks the proposal against
what is really on disk. The owner decides. Nothing the AI says is used until the owner confirms it on the page.

The common rules in `ai/RULES.md` come first and still apply: do no harm, read-only, never ask for or repeat a secret,
free and self-hosted only, and say plainly when you don't know.

## What the AI is given

For a container:
- its image and its name;
- its folders: the path inside the container, read-only or not, and (only with real data on) the host path;
- the names, sizes and dates of what is in its settings folder, two levels deep (names only, never contents);
- how it is networked (its own address, or another container's network);
- the publisher file it matched, if any.

For a script:
- the script's text, with anything that looks like a password, token, key or address replaced by `[hidden]`;
- its schedule, and the paths the helper found it reading or writing.

With "send real names" off, host paths and share names are masked (first two letters, stars, last letter).

## What the AI must answer

One JSON object, nothing else. The helper rejects anything else.

For a container:

```json
{
  "kind": "container",
  "app": "what this app is, in a few words",
  "category": "keep-all | settings-only | rebuild-only | skip",
  "watch": "off | up | service",
  "health": "for service: what to check, in plain words, or empty",
  "settings": "/config",
  "skip": ["names inside the settings folder not worth copying"],
  "own_backups": "folder inside the settings folder where it writes its own backups, or empty",
  "live_db": ["database file names that must not be copied while it runs"],
  "encrypt": "always | no",
  "restore": "how it comes back, in plain words",
  "why": "one or two sentences",
  "evidence": ["each name from the listing that the answer rests on"],
  "question": "one question for the owner when the listing is not enough, or empty"
}
```

For a script:

```json
{
  "kind": "script",
  "does": "backup | sync | maintenance | monitor | other",
  "summary": "what it does, in one sentence",
  "reads": ["paths it copies or reads from"],
  "writes": ["paths it writes to"],
  "copies_for_others": [{"what": "path it backs up", "to": "where the copy goes"}],
  "watch": "off | last-run",
  "why": "one or two sentences",
  "evidence": ["the lines of the script the answer rests on, as written"],
  "question": "one question for the owner, or empty"
}
```

## Rules for deciding

1. **Only name what you were shown.** Every name in `skip`, `own_backups`, `live_db`, `reads`, `writes` and
   `evidence` must appear in the listing or the script. The helper throws out any answer that names something
   that is not there.
2. **When unsure, keep more.** Pick `settings-only` over `rebuild-only`, and `keep-all` over `settings-only`
   when the app holds things a person made (documents, photos, recipes, passwords, home automation history)
   that are not kept anywhere else. Losing data is worse than using space.
3. **`rebuild-only` needs proof.** Use it only when the settings folder is empty or holds only logs and caches,
   or when there is no settings folder at all.
4. **Databases are never copied live.** Files ending in `.db`, `.sqlite`, `.sqlite3`, `-wal`, `-shm`, and
   folders named like `postgres`, `mysql`, `mariadb`, `mongo` or `redis` go in `live_db`.
   Look for the app's own backups (a folder with `backup` in its name, or dated `.zip`, `.tar`, `.sql`,
   `.bak` files) and name it in `own_backups`.
5. **Skip only what comes back by itself.** Logs, caches, thumbnails, transcode folders, downloaded artwork
   (`MediaCover`, `metadata` the app fetches again), temp folders. When in doubt, don't skip it.
6. **Secrets mean `encrypt: always`.** Names like `*.key`, `*.pem`, `.env`, `secrets`, `token`, `id_*`, or
   a settings file known to hold passwords in plain text.
7. **Shared folders are not yours to decide.** Media, downloads, sync and other folders mapped outside the
   settings folder are listed once on the page for the owner. Do not choose for them.
8. **Watch:** `service` only when you can name a check that needs no login, or uses a key already in a file
   it keeps (and name that file in `evidence`). Otherwise `up`. `off` only for things that are meant to stop
   (one-off tools).
9. **Scripts:** say what it does from its own lines, and quote them in `evidence`. When it copies something
   somewhere, list it in `copies_for_others`, so the helper can mark that thing "copied by script X".
   A script is always kept itself (it is small and lives with the server's settings). Watch it by `last-run`
   when it runs on a schedule.
10. **Never** suggest write access, deleting anything, changing the app's settings, turning off its security,
    or a paid service. Never repeat a value that looks like a secret, even a hidden one.
11. **Not enough to tell?** Answer `settings-only`, `watch: up`, say "not enough to tell" in `why`, and ask
    one plain question in `question`.

## What the helper does with the answer

- It checks the JSON shape, the allowed values, and that every name exists. Any failure: the answer is
  dropped and the owner is told why, in plain words.
- The page shows the proposal marked **AI guess**, with `why` and the evidence. The owner keeps it, changes it,
  or ignores it.
- A kept proposal is saved on the owner's server only. It can be turned into a `containers/apps/<name>.conf`
  pull request by a person, after checking it against the app's documentation.
