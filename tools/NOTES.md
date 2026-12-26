# tools/ notes (Third-party integrations)

Owner: the Third-party integrations thread. Other parts read these files; they ask this owner for changes (W5).

## Scope

- Profiles for tools people already run: backup, sync and copy tools (the look reads what folders they cover),
  and detection-only profiles for update, monitor, notify, proxy, tunnel, vpn and ddns tools.
- How the look recognises a tool: `match`, `plugin`, `script-words`, `reads`, `reads-kind` (keys in README.md).
- Not here: the look's own code (Discovery and Setup, helper/look/), setup page cards (Interface, helper/setup/),
  router and device profiles (Profile library, devices/).

## Files

- `tools/*.conf`: one profile per tool (32 now).
- `tools/README.md`: the keys and what each kind means.
- `tools/NOTES.md`: this file.

## Rules that matter most

- **B2:** every integration needs the owner's OK. A profile that only detects the tool or reads its files is fine.
  Anything that talks to a tool's API or adds a program goes under `watch` as "proposed" and waits.
- **B4:** only tools that are free (or free to use), self-hostable, maintained, common in homelabs, and have an
  API or readable files.
- **G5.1, G5.2 / P5:** integrate, don't recreate; prove what a tool covers, don't trust it. Fill gaps only.
- **S2:** `never-read` lists files with keys, tokens or passwords. Those are never opened.

## Decided

- 2026-12-18: tool kinds beyond backup (update, monitor, notify, proxy, tunnel, vpn, ddns), detection only.
  Keys `never-read`, `names-from` and `way-in` (library PR 2).
- 2026-12-19: folder-to-tool mapping ("this tool also copies this folder") is a setup page answer. Profiles need
  nothing more for it (watcher PR 22).
- 2026-12-25: the look adds hints for tools whose folders it can't read for sure: `mentions` and `uses` for
  backup scripts, Syncthing `not-mapped` (watcher 0f536bd, by the look thread; look/tools.go, setup/keep.go and
  FORMATS.md only). No tools/ file changed. Those keys are look output, not profile keys.

## Left to do

- 19 profiles say `checked = not yet`: compare each with its official page.
- No profile talks to a tool's API yet. Each one needs the owner's OK first (B2).
