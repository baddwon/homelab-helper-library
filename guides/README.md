# Platform guides

One guide per platform. Each has the same parts, so the helper AI can rely on them:
how to recognise the platform from a scan, where things live and whether to back them up,
things to know, and things to never suggest.

| Guide | Platform | Tested |
| --- | --- | --- |
| `unraid.md` | Unraid | yes (project's own servers) |
| `proxmox.md` | Proxmox VE | no |
| `truenas.md` | TrueNAS SCALE | no |
| `linux-docker.md` | Debian / Ubuntu / similar with Docker | no |
| `synology.md` | Synology DSM | no |

The guides are short on purpose. Details come from the official documents in the library
(`../platform/*.source`). If a guide and the live server disagree, the server wins and the AI says so.
