# Guide: safe steps

## Use this for
Every answer that proposes something the owner might do.

## What it is
The project's order of importance: never lose data, then secure, then works, then easy, then extras.
A good step is small, read-only where it can be, and can be undone. Say how to check before how to change.

How to shape a step:
1. **Look**: a command that only reads (`cat`, `ls`, `docker ps`, `docker logs`, `docker inspect`).
2. **Copy first**: before a change to a settings file, make a dated copy next to it
   (`cp settings.xml settings.xml.2026-01-01`).
3. **Change one thing**, then check again the same way as step 1.
4. **Way back**: say how to undo it (put the copy back, restart).

## How to tell a risky step
- It deletes, overwrites, formats, prunes or "cleans up" anything.
- It opens a port on the router, turns off a password or HTTPS, or puts a page on the internet.
- It stops a backup, a sync, a check or an alert.
- It changes a database file directly, or copies one while the app is running.
- It gives a container more access: the Docker socket, `privileged`, host network, write access to host folders.
- It runs updates. The helper never runs updates; it checks that the owner's update tool works.

## When something is wrong: look first
Find out what is wrong before proposing a fix. One look, one guess, one small step.

## Never suggest
- `rm`, `docker system prune`, `docker volume rm`, `mkfs`, wiping a disk, or "start fresh".
- Opening a port or exposing a page to fix access. Suggest the owner's existing front door or VPN instead,
  if the look found one.
- Turning off encryption, a password, a check, an alert or a backup.
- A paid service, or a free hosted one as the default.
- Anything that needs a secret typed into the chat. Secrets go in through the helper's own secrets store.

## Sources
`helper/RULES.md` (priorities G6, never destroy S5, least privilege S1, no updates U1) in the helper's code.
