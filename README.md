# Homelab Helper library

The shared knowledge Homelab Helper works from: **profiles** that describe things it may find, and **links**
to the official documentation its optional local AI reads. Nothing here is specific to anyone's own setup.

## How the helper uses it

Homelab Helper asks the same seven questions of everything it finds, and the profiles hold the answers:

1. What are you?
2. What do we need to do with you?
3. Where do you store things?
4. What do you do, and what do you work with?
5. How can we check you?
6. How can we rebuild you, and what is needed first?
7. How do we make sure you keep running?

Discovery happens in stages, each needing more trust than the last:

| Stage | What it looks at | Profiles used |
| --- | --- | --- |
| Server discovery | the box it runs on: its platform, containers, scheduled scripts, add-ons | `platform/`, `containers/`, `tools/` |
| Network discovery | other devices it can reach without logging in | `devices/` |
| Closer look | a device or app the owner grants read-only access to | `devices/`, `guides/access/` |

When nothing matches, the helper uses a generic profile and, if the owner has a local AI, follows the AI
rules in `ai/RULES.md` and `containers/AI-RULES.md` to suggest answers that the owner confirms.

## Folders

| Folder | Holds |
| --- | --- |
| `platform/` | one **platform profile** per operating system (where it keeps templates, scripts, settings), plus links to its docs |
| `hardware/` | one **hardware profile** per server model or motherboard: drive bays, slots, memory limits |
| `containers/` | one **container profile** per app, one per image publisher, and a generic fallback |
| `tools/` | one profile per backup or sync tool: how to find it and read what it already covers |
| `devices/` | one **device profile** per kind of device (switch, router, NAS...), with shared read-only scripts |
| `guides/` | short rules per platform, and `guides/access/`: how to make a read-only account on each kind of device |
| `host/` | the optional **host script** `hh-host`: a few fixed jobs the server runs itself, each off until the owner allows it |
| `ai/` | the local AI's common rules (`RULES.md`) and short topic guides it is given with a question (`guides/`) |
| `runtime/`, `publisher/`, `app/` | links to official documentation for the AI to read |

Each folder's README lists the keys its profiles use. Every profile names the official page its facts come
from (`source`) and when someone last checked it (`checked`).

## Documentation links (`.source` files)

The library holds **links, not copies**. Each `.source` file says where one set of official documentation
lives and which parts to pull. The helper pulls them onto the owner's own machine, so nobody redistributes
anyone's docs and the owner always reads the current version.

```ini
# name.source: one line on what this is.
[source]
name     = short-name            # folder name on disk, lowercase
title    = Human title
covers   = platform:<name>       # what questions it answers (platform:, runtime:, publisher:, app:, role:)
kind     = git                   # git (a public repository); web pages later
url      = https://example.com/owner/repo
branch   = main
pull     = /docs/**/*.md         # only these files (comma separated); keep it small
license  = see the repository
refresh  = monthly               # how often the tool pulls again
```

After a pull, everything is plain files: `knowledge/library/<name>/SOURCE.txt` (url, commit, date) and
the documents exactly as published. No database.

The AI does not get "trained". Before it answers, the helper searches these documents and gives the AI only
the matching passages, with the rule: answer only from these, name the file, otherwise say "not in my
documents". Where a guide and the live server disagree, the server wins and the AI says so.

## Adding to the library (pull request)

1. Copy a profile of the same kind, change it, and keep every key the folder's README lists.
2. Facts from official documentation only, linked in `source`.
3. Nothing from your own setup: no names, addresses, domains or paths of your own. Examples use made-up
   values (`192.0.2.x`, `example.com`).
4. Scripts follow the rules in `devices/README.md`: read-only, variables only, `DRY_RUN=1`.
5. The checks in `.github/workflows/check.yml` must pass.
