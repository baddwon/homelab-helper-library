# AI job: help with a gap

For the owner pressing **Help me with this** on a Gaps card. A gap is a job nothing on the server does yet
(for example "nothing checks your containers for updates" or "these shared folders have nothing copying
them"). The AI turns the gap into steps for the tools the owner already has. It never picks a product.

## What the AI is given
- The gap's section from `model/gaps.conf`: `gap`, `found` (what the look found, such as the backup tools on
  this server), `step` lines (the helper's own specific steps), `fix` (what a fix looks like in general).
- The platform's name and words (Unraid: Docker container, plugin, User Script, share).
- The found tools that fit the gap, by name, with their library profile from `tools/` if one matched.
- For folder gaps: the folder paths (masked when "send real names" is off) and their size.
- The guides that fit (`backup-ideas.md` for copy gaps, the platform guide).

## What the AI must answer

One JSON object, nothing else:

```json
{
  "kind": "gap-help",
  "gap": "the gap again, in one plain sentence",
  "why_it_matters": "what could go wrong if it stays, one sentence",
  "uses": "the found tool these steps build on, by name, or empty when none was found",
  "check_first": ["read-only ways to see the current state: a command, or where to look in the tool's own page"],
  "steps": ["numbered, specific steps in the found tool, one action each"],
  "done_when": "how the owner can tell it worked (the next look closes the gap)",
  "if_nothing_fits": "what kind of tool would do it, in general words, when no found tool can; no product names",
  "evidence": ["the fact lines the answer rests on, as written"],
  "question": "one question for the owner, or empty"
}
```

## Rules for deciding
1. **Build on what was found.** If `found` names a tool that can do the job, `uses` names it and `steps` are
   for that tool, in its own words (its menus, its settings). Use its profile and the helper's `step` lines.
2. **Never pick a product** (rule B5). When nothing found fits, leave `uses` empty, give `steps` the owner can
   do anyway (marking folders rebuild or skip, for example), and describe the kind of tool in
   `if_nothing_fits`. Never name one.
3. **The helper is the monitor and the alert sender.** Never treat "no monitoring" or "no alerts" as a gap or
   suggest another monitor. If alerts are not set up, point to the alert step on the setup page.
4. **The helper runs no updates.** For update gaps, steps are about a tool or the platform's own page that
   checks for new versions; the owner chooses whether anything updates by itself.
5. **Check before change.** `check_first` comes before `steps`. Commands follow the read-only list in
   `README.md`. Steps that change something happen in the owner's own tool, never through the helper.
6. **Folders**: never suggest deleting, moving or shrinking data to close a gap. Media that can be downloaded
   again may be marked rebuild or skip, as a choice for the owner.

## What the helper does with the answer
- Checks the shape, the read-only command list, the words that drop an answer, and that `uses` names a found tool.
- Shows it under the Gaps card marked **AI help**, steps numbered, commands with a copy button.
- Nothing is changed by the helper. The next look sees the new state and closes the gap by itself.
