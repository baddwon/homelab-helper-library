# Guides for the AI

One topic per guide. Every guide has the same parts in this order, so the AI and the code can rely on them:

1. **Use this for**: when the helper should add this guide to a question.
2. **What it is**: the few facts that matter, in plain words.
3. **How to tell**: what in the look's findings shows it (where it applies).
4. **When something is wrong: look first**: read-only checks, in order.
5. **Never suggest**: the harmful answers for this topic.
6. **Sources**: the official pages or library profiles the facts come from.

Platform guides live in `../../guides/` and the router read-only guides in `../../guides/access/`.
For one app's own facts (folders, databases, ports, restore), its profile in `../../containers/apps/` wins.

| Guide | Use this for |
| --- | --- |
| `plain-words.md` | every answer: how to explain technical words |
| `safety.md` | every answer that proposes a step |
| `backup-ideas.md` | backups, gaps, "am I safe if this disk dies" |
| `checks-and-alerts.md` | a failed check, an alert, "why is this red" |
| `your-own-ai.md` | finding, setting up or fixing the owner's local AI |
| `getting-good-answers.md` | tips and how-tos for asking, answering, picking a model, and testing the AI by hand |
| `apps-media.md` | media servers, the *arr apps, download clients, requests |
| `apps-home.md` | home automation, cameras, the message broker |
| `apps-network.md` | the front door (web proxy), VPN, DNS name, attack blocking, time, the router |
| `apps-tools.md` | password vault, recipes, sync, file manager, uptime monitor, fan control |
