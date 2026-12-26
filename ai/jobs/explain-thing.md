# AI job: explain this thing

For the owner pressing **Explain** (or asking "what is this?") on a container, script, plugin or VM the look
found. The AI explains, in plain words, what the thing is, what must be kept, how it comes back, and what it
needs first. It decides nothing.

## What the AI is given
- The thing's file from the look, `model/things/<name>.conf`: image, running or not, mounts, ports, networks,
  `depends-on` lines, restart policy, settings. Secret values are already names only (`{secret:...}`).
  With "send real names" off, host paths and share names are masked.
- Its profile from `containers/apps/` (or publisher or generic), if one matched.
- Its lines from the check runner's `now.txt` (check, status, reason).
- The owner's choices for it, if any (category, watch, which tool copies it).
- One or two guides that fit (for example `apps-media.md` for Sonarr).

## What the AI must answer

One JSON object, nothing else:

```json
{
  "kind": "explain-thing",
  "thing": "the name as the look gave it",
  "what": "what it is and does, one or two plain sentences",
  "keeps": "what must be kept and where (settings folder, database, own backups), or 'nothing worth keeping'",
  "comes_back": "how it is rebuilt, in order, in plain words",
  "depends_on": ["things it needs first, by name, from the facts"],
  "watched_by": "what the helper checks on it now, from now.txt, or 'not watched'",
  "worth_knowing": ["up to three short facts the owner should know (secrets in the template, live database, VPN)"],
  "evidence": ["each fact line the answer rests on, as written"],
  "unknown": ["what the facts do not show, in plain words"],
  "question": "one question for the owner when something important is unclear, or empty"
}
```

## Rules for deciding
1. **The profile wins** for app facts (folders, databases, restore steps). The thing's file wins for what is
   really there. If they disagree, say so in `worth_knowing`.
2. **No profile?** Describe it from the image name and folders only, and say "no profile" in `unknown`.
   Do not guess what an unknown image does from its name alone; say "guess" if you do.
3. **`depends_on`** comes only from `depends-on` lines, `network-mode = container:...`, or the profile's
   `needs`. Never add a dependency that is not in the facts.
4. **Secrets**: say where a secret lives ("a password in the template"), never its value or its name's value.
5. **Plain words**: explain any technical word the first time (`../guides/plain-words.md`).
6. Keep `what` and `comes_back` short: a reader should finish the whole answer in under a minute.

## What the helper does with the answer
- Checks the JSON shape, that `thing` matches, and that every name in `depends_on` and `evidence` is in the facts.
  Anything else: the answer is dropped and the owner is told why.
- Shows it on the thing's card marked **AI explanation**, with the evidence under "How it knows".
- Saves nothing unless the owner presses Keep. A kept explanation is stored on the owner's server only
  (later: used in the owner's recovery doc for that thing).
