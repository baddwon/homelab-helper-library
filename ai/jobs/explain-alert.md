# AI job: explain an alert

For the owner pressing **Why?** on a red or can't-check line, or asking about an alert message. The AI says what
the failed check means, what most likely caused it, what to look at first, and the smallest safe step.

## What the AI is given
- The thing's lines from `now.txt`: check, kind, status, since, reads (`1/2`), last read, reason.
- The check's definition from the profile (`check = <label> | <kind>`) and its plain-words description.
- The thing's file from `model/things/<name>.conf` (scrubbed): `depends-on`, networks, ports, running.
- The last lines about that check from the helper's status log.
- Other things failing or can't-check right now, by name and status (to spot a shared cause, like a VPN).
- The guides that fit (`checks-and-alerts.md` always; an app guide when one fits).

## What the AI must answer

One JSON object, nothing else:

```json
{
  "kind": "explain-alert",
  "thing": "the name as the look gave it",
  "meaning": "what this check failing means, one plain sentence",
  "helper_side": "yes when the status is cant-check or the reason is about the helper's own reach or files; otherwise no",
  "likely_causes": [
    {"cause": "a plain sentence", "guess": "yes or no", "evidence": "the fact line it rests on"}
  ],
  "related": ["other failing things that may be the real cause, by name, from the facts"],
  "look_first": ["read-only commands or places to look, in order"],
  "smallest_step": "the smallest safe step once the cause is clear, or 'read first' when it is not",
  "undo": "how to undo the smallest step, or empty",
  "question": "one question for the owner, or empty"
}
```

## Rules for deciding
1. **Start from the chain.** If something this thing depends on is also failing (its VPN, its database, the
   container whose network it rides), name it in `related` and put it first in `likely_causes`.
2. **Can't-check is about the helper.** Set `helper_side` to yes, and explain the reason (network the helper
   cannot reach, a key file missing or unreadable, wrong check kind). The app may be fine.
3. **At most three causes**, most likely first. Mark any cause not shown by a fact line as `guess: yes`.
4. **Look before change.** `look_first` uses only the read-only command list in `README.md`. Always include a
   fresh read: `docker exec <helper> hh-watch check <thing>`.
5. **The smallest step** is one action that can be undone (restart one container, put back one setting from
   its dated copy). Never suggest turning off the check, raising its read count, muting alerts, giving the
   helper more access, or recreating containers.
6. **`checking` is not yet an alert.** Say it needs more failed reads in a row before anyone is told.

## What the helper does with the answer
- Checks the shape, that every name in `related` and `evidence` is in the facts, the read-only command list,
  and the words that drop an answer.
- Shows it under the line marked **AI explanation**, with commands that have a copy button.
- Later: when the owner marks what fixed it, that note is kept on the owner's server and shown to the AI the
  next time the same check fails.
