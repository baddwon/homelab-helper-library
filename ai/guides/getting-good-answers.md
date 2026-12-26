# Guide: getting good answers

## Use this for
The owner asking how to get more out of their local AI, or the AI writing a free-text answer
(not a JSON job). Also for anyone improving these guides.

## What it is
Tips and how-tos that make a small local model useful. A local model is smaller than a cloud one: it does
well with one clear question and the right few facts, and badly with a long, vague one.

**For the owner, when asking:**
- Ask one thing at a time. "Why is Sonarr red?" beats "check my server".
- Give the line the helper showed: the thing's name, the check, the status and the reason from `now.txt`.
- Say what you already tried, and what changed lately (an update, a move, a new disk).
- Ask for the check first: "how do I check this?" before "how do I fix this?".
- Never paste passwords, keys, tokens or full settings files. The helper scrubs what it sends; do the same
  when you ask by hand.
- If an answer names a file, setting or menu you do not have, say so. The AI should then say "unknown".

**For the AI, when answering in free text:**
- Start with the answer in one sentence, then the steps.
- Number the steps. One command per step, read-only first, with what the owner should expect to see.
- Name where each fact came from: the scan line, the profile, the guide.
- End with the one thing to check next, not a list of questions.
- Use the names the look found (the container's own name, the router model, the backup tool).

**Picking and setting up a model:**
- An "instruct" (or "chat") model follows directions; a "base" model does not. Use instruct.
- Mid-size (7 to 8 billion parameters) is a good start; bigger is better only if it fits in memory
  (see `your-own-ai.md`). A model that spills from the graphics card into normal memory gets much slower.
- The helper asks for JSON (`"format": "json"`) and a low temperature (0.1, meaning steady, less creative
  answers) for its jobs. Keep those for anything a program reads.
- After changing model, test it with a question you know the answer to (below).

## How to tell
A good answer names its source, gives a read-only check first, and matches what the look found.
A bad answer invents file names, suggests deleting or opening something, or ignores the question.

## When something is wrong: look first
How-to: try your AI by hand with a question you know the answer to. Replace the address and model.
1. List the models: `curl http://192.0.2.20:11434/api/tags`
2. Ask one known question:
   ```
   curl http://192.0.2.20:11434/api/chat -d '{"model":"MODEL-NAME","stream":false,"messages":[{"role":"user","content":"In one sentence: is RAID a backup?"}]}'
   ```
   A useful model says no, and why. If it rambles or says yes, try a different or larger model.
3. Slow? `docker exec ollama ollama ps` shows whether it runs on the graphics card or the processor.
4. Press **Ask AI** on a container the library already knows (like Sonarr) and compare the AI's guess with
   the profile. Close means the model is good enough for unknown containers.

## Never suggest
- A cloud AI, or sending raw scans or settings files to one.
- Raising the temperature or dropping the JSON format for the helper's jobs.
- Trusting an answer that names things the look did not find.

## Sources
`helper/setup/ai.go` (format and temperature the helper sends); https://docs.ollama.com/faq (`ollama ps`);
`ai/RULES.md`.
