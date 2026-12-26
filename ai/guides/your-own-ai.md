# Guide: your own AI

## Use this for
Finding the owner's local AI, setting it up for the helper, or working out why "Ask AI" fails.

## What it is
- The helper's AI is optional and always the owner's own. It never uses a cloud AI. Today it talks to
  **Ollama** (a free program that runs AI models on your own computer). The setup page asks for the address
  of the computer running Ollama, then lists the models it has.
- Ollama answers on port **11434**. Out of the box it only answers on the same computer. To let the helper
  reach it from another machine, Ollama must listen on the network (`OLLAMA_HOST=0.0.0.0:11434`). In the
  official container this is already how it listens; you choose whether to publish the port.
- Models live in `/root/.ollama` inside the official container (on Linux installs:
  `/usr/share/ollama/.ollama/models`). They are big downloads but can be downloaded again, so they need no backup.
- **Open WebUI** is a chat page that many people put in front of Ollama. The helper does not use it; it talks
  to Ollama directly. Its own chats and users are in its data folder (see its profile).
- **Model size** (a rough guide, not a promise): a model's file size is about what it needs in graphics-card
  memory, or in normal memory if there is no graphics card, plus some room to think. Small models (around 3
  billion "parameters", the model's size) fit in about 4 GB; mid-size models (7 to 8 billion) want about
  8 GB; larger ones want 16 GB or more. With no graphics card, answers are much slower but still work.
  The helper's jobs need a model that follows instructions and answers in JSON; an "instruct" model of mid
  size is a good start. Model names change often: check the Ollama library page for current ones.
- How much text the model reads at once (its context) defaults to 4096 tokens in Ollama. The helper keeps
  its questions short for that reason.

## How to tell
- The look finds a container whose image matches `ollama` or `open-webui` (library profiles).
- A computer on the network answering on port 11434 may be Ollama.
- The setup page's model list is empty: the helper reached nothing, or Ollama has no models yet.

## When something is wrong: look first
Run these on the computer that runs Ollama, or on the server for the address check. Replace the address.
1. Is it running? `docker ps --filter name=ollama` (or, on a normal install, `ollama --version`)
2. Does it answer, and which models does it have? `curl http://192.0.2.20:11434/api/tags`
3. Same check from the helper's own container, to prove the helper can reach it:
   `docker exec <helper container> curl -s http://192.0.2.20:11434/api/tags`
4. Model list empty? See what is installed: `docker exec ollama ollama list`
5. Slow or failing answers? See what is loaded and whether it runs on the graphics card or the processor:
   `docker exec ollama ollama ps`
6. Works on its own computer but not from the helper: Ollama is listening only on itself, the port is not
   published, or a firewall between them blocks it.

## Never suggest
- Publishing port 11434 to the internet, or forwarding it on the router. Ollama has no password; keep it on
  the home network.
- A cloud AI or a paid AI service.
- Sending raw scans, passwords or the hide-words list to any AI. The helper scrubs what it sends.
- Downloading a model without telling the owner its size.

## Sources
https://docs.ollama.com/faq (network address, model folder, context length, `ollama ps`);
https://docs.ollama.com/docker (container image and folder);
https://docs.openwebui.com/tutorials/maintenance/backups (Open WebUI data folder);
`containers/apps/ollama.conf`, `containers/apps/open-webui.conf` in this library.
