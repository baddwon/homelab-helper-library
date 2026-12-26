# Guide: checks and alerts

## Use this for
A failed check, an alert message, a red line on the status page, or "why did I get this".

## What it is
- The helper is the monitor. Its check runner (`hh-watch`) runs each thing's checks on a timer and writes
  what it sees to `/config/status/now.txt`. The helper is also the alert sender (`hh-alert`, built on
  Apprise-Go). Never call monitoring or alerts a gap. If the owner gets no alerts, point them to the alert
  setup on the setup page.
- Each check comes from the thing's profile (`check = <label> | <kind>`), or the owner's own changes.
- **Check kinds**: `running` (the container is up and not restarting over and over), `http` (a web page
  answers), `api` (the app's own status answers, using a key the app keeps in a file), `script` (a small
  read-only script in the library), `newest` (the newest file in a folder is recent enough), plus update
  and exposure checks.
- **Status words in `now.txt`**:

| Status | Means |
| --- | --- |
| `new` | not read yet |
| `ok` | fine |
| `warn` | works, but the app reports something to look at; no alert |
| `checking` | failed, but not enough fresh reads in a row yet (the `seen` column shows e.g. `1/2`) |
| `failed` | failed enough fresh reads in a row; one alert was sent |
| `quiet` | failing during a maintenance window the owner set; no alert |
| `cant-check` | the helper could not run the check at all (the `reason` column says why); told once after a day |

- An alert needs a number of fresh failed reads in a row (two to start with; profiles and the owner can
  change it). That stops one slow answer from waking anyone.
- **Alert levels**: `urgent` (data at risk or something important down now; goes out even in quiet hours),
  `problem` (broken, needs the owner soon), `notice` (good to know). "OK again" follows when it recovers.
- When lots breaks at once, the storm rule sends one "started" message, holds the rest, then one summary.
- A `cant-check` is about the helper, not the app. Common reasons: the app is on a network the helper
  cannot reach, a key file is missing or unreadable, or the check is not the right kind for the thing.

## When something is wrong: look first
1. Read the thing's line in `now.txt`: status, how long, how many reads, and the reason.
   `docker exec <helper container> cat /config/status/now.txt`
2. Ask the check runner for a fresh read of just that thing:
   `docker exec <helper container> hh-watch check <thing>`
3. Is the container itself running? `docker ps --filter name=<thing>`
4. What did the app say last? `docker logs --tail 50 <thing>`
5. For `cant-check`, fix what the reason names (network, key file, address). The app may be fine.
6. Planned work coming up? The owner can set a maintenance window so it shows `quiet` instead of alerting.

## Never suggest
- Turning a check off, raising the number of reads, or muting alerts just to stop noise. Explain why the
  check fails first. The owner may choose to change it.
- Restarting or recreating containers as a first step. Read first.
- Giving the helper more access (Docker socket, write access) to make a check pass. That is a named
  permission only the owner can choose.

## Sources
`helper/NOTIFICATIONS.md` and `helper/FORMATS.md` in the helper's code; `containers/README.md` (check kinds)
in this library.
