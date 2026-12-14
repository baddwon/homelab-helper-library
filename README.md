# Homelab Helper library

Documentation the Homelab Helper AI reads, and short rules for each platform.

The helper AI (a local model such as one running in Ollama) does not get "trained". It gets a library:
before it answers a question about a platform or an app, it searches these documents and must name the
file it used, or say "not in my documents".

This repository holds **links, not copies**. Each `.source` file says where one set of official documentation
lives and which parts to pull. The tool pulls them onto your own machine, so nobody redistributes anyone's
docs, and you always read the owner's current version.

## Folders

| Folder | What | Examples |
| --- | --- | --- |
| `platform/` | the operating system of the box: its docs (`.source`) and its **platform profile** (`.conf`), which tells the helper's look where that platform keeps things | Unraid, plain Linux with Docker, Proxmox, TrueNAS |
| `runtime/` | what runs the apps | Docker |
| `publisher/` | who builds the container images | LinuxServer.io, hotio, binhex |
| `app/` | one app with its own docs | Gluetun |
| `containers/` | how the helper treats each container it recognises: what to keep, what to watch, how it comes back; plus the AI rules for ones it doesn't | Plex, Sonarr, Vaultwarden |
| `tools/` | backup and sync tools (Syncthing, Duplicati, Kopia, Backrest...): how to find them and read what they already cover | Syncthing, Duplicati |
| `devices/` | device profiles with shared read-only scripts that run from variables | Juniper EX, UniFi UDM |
| `guides/` | the project's own short rules per platform (not pulled from anywhere) | Unraid, Proxmox, TrueNAS, Linux + Docker, Synology |

## A `.source` file

```ini
# name.source: one line on what this is.
[source]
name     = short-name            # folder name on disk, lowercase
title    = Human title
covers   = platform:unraid       # what questions it answers (platform:, runtime:, publisher:, app:, role:)
kind     = git                   # git (a public repository); web pages later
url      = https://github.com/owner/repo
branch   = main
pull     = /docs/**/*.md         # only these files (comma separated); keep it small
license  = see the repository
refresh  = monthly               # how often the tool pulls again
```

## On disk after a pull (human-readable, no database)

```
knowledge/
  library/
    unraid/
      SOURCE.txt                 # url, commit, date pulled
      docs/unraid-os/...         # the files exactly as published
```

## Platform guides

Each guide in `guides/` has the same parts: how to recognise the platform from a scan, where things live
and whether to back them up, things to know, and things the AI must never suggest. Where a guide and the
live server disagree, the server wins and the AI says so. Tested on a real box so far: Unraid.

## Read-only access how-tos

`guides/access/` has one page per device: the simplest way to see what is needed (files first, then
no-login checks, then a read-only account), with test and remove steps, written from vendor docs.

## Use it with any local model

Pull the sources, search them for the passages that match a question, and give only those passages to the
model with the rule "answer only from these documents, name the file, otherwise say: not in my documents".
Homelab Helper does exactly that; the related app profiles live in `homelab-watcher-profiles`.

## Adding a source (pull request)

1. Official documentation only (the project's own docs or wiki), publicly readable.
2. `pull =` only the useful parts: English, text files, no images, no translations, no vendored code.
3. One `.source` per project, in the folder that fits.
4. Nothing from your own setup in the file.
5. The check in `.github/workflows/check.yml` must pass: the repository and branch exist and `pull =` finds files.
