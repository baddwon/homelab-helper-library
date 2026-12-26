# ai/ (Local AI): notes

Owner: **Local AI**. This file is that part's memory: scope, files, what is decided, what is left.
Keep it short and current. This library is public, so no real names, addresses, domains, usernames or time zone (rule H).

## Scope
The helper's optional local AI: the common rules, one rules file per job, the guides it is given, the test
examples, and the helper code that asks the owner's AI. The AI reads, explains and proposes. Code checks every
answer. The owner decides. Rules that matter most: A1-A6, D1 (cloud AI never reads raw scans, maps or the
hide-words list), S2 (no secrets in or out).

## Files
- Library: `ai/RULES.md` (common rules, A1), `ai/jobs/` (one file per job, A2), `ai/guides/` (topic and app
  guides), `ai/tests/` (examples with known answers, A5), and `containers/AI-RULES.md` (the first job; the helper
  reads it at this path). Container profiles `ollama.conf` and `open-webui.conf` are the Profile library's.
- Helper: `helper/setup/ai.go` (Ask AI: builds the request, checks the answer, saves a kept guess).
  The rest of `helper/setup/` belongs to Interface.

## Decided
- Ollama only, through its own API (`/api/tags`, `/api/chat`). Other local AI tools would be a new integration (B2).
- Requests: `format: json`, temperature 0.1, `num_ctx` 8192 (Ollama's 4096 default cut questions off), `think: false`
  with one retry without it on an Ollama that does not know it.
- Only private (home network) AI addresses are used.
- Guides keep six parts in order (use this for, what it is, how to tell, look first, never suggest, sources).
- Jobs answer one JSON object. Commands only from the read-only list in `ai/jobs/README.md`; listed words drop an answer.
- No new jobs or code without the owner's OK. The owner chose jobs before the `hh-ai` code.

## Jobs
| Job | Rules | Helper side |
| --- | --- | --- |
| Sort a thing | `containers/AI-RULES.md` | built (`setup/ai.go`) |
| Explain this thing | `ai/jobs/explain-thing.md` | not built |
| Help with a gap | `ai/jobs/gap-help.md` | not built |
| Explain an alert | `ai/jobs/explain-alert.md` | not built |

## To do (each waits for the owner's OK)
- `hh-ai` in Go (own folder): one way to build every request (common rules, job rules, fitting guides, scrubbed
  facts), the shared answer checks, and `hh-ai test` over `ai/tests/`. `setup/ai.go` would call it.
- Knowledge base, plain files, searched per question: shared (library guides, profiles, pulled official docs) and
  the owner's own on their server (look findings, choices, corrections to AI guesses, past alerts and what fixed
  them, recovery docs). Never pushed, never sent to a cloud AI.
- Later jobs: recovery doc section, Ansible tasks.
