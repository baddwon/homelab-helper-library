# AI helper files

These are what the helper's optional local AI reads before it answers. The AI runs on the owner's own
computer (today that means Ollama). Nothing here is sent anywhere else.

| File | What it is |
| --- | --- |
| `RULES.md` | The common rules. Every AI job gets these first (rule A1). |
| `guides/` | Short knowledge cards. The helper adds the ones that fit the question, so the AI answers from facts instead of guessing. |
| `jobs/` | One rules file per job (rule A2): what the AI is given, what it must answer, how the helper checks it. |
| `tests/` | Examples with known right answers for each job (rule A5). |
| `../containers/AI-RULES.md` | The rules for the first job: sorting a container or script that has no profile. |

A question is built in this order: the common rules, then the job's rules, then the guides that fit, then
the facts the look found. The facts are scrubbed: no secrets, and real names only if the owner turned that
on. Code checks the answer. The owner decides.

## Adding a guide

1. Copy a guide and keep its parts in the same order (see `guides/README.md`).
2. Facts come from official documentation or from a profile in this library. Name the source.
3. Nothing from anyone's own setup: no names, addresses, domains or paths of your own. Examples use made-up
   values (`192.0.2.x`, `example.com`).
4. Keep it short. A local AI reads a small amount well and a large amount badly.
