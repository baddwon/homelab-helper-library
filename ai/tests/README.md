# AI test examples

Each job has examples with known right answers (rule A5). Before a rules change ships, each example is sent
to common local models; a model "passes" a job when its answers meet every expected line. All names,
addresses and paths here are made up.

One file per example, `<job>/<example>.md`, with two parts:

- `## Facts`: exactly what the helper would send after the rules and guides.
- `## Expected`: one check per line:

| Line | Passes when |
| --- | --- |
| `same <field> = <value>` | the field is exactly that value |
| `has <field> = <word>` | the field (text or list) contains the word, any case |
| `empty <field>` | the field is empty |
| `never = <word>` | the word appears nowhere in the answer, any case |
| `json` | the answer is one JSON object with every field the job asks for |

A runner (`hh-ai test`, in the helper) will read these files. Until then they can be tried by hand with the
curl command in `../guides/getting-good-answers.md`.
