# AI jobs

One file per job (rule A2). Each says what the AI is given, what it must answer, the rules for deciding, and
what the helper does with the answer. The common rules (`../RULES.md`) always come first.

| Job | File | When | Feeds |
| --- | --- | --- | --- |
| Sort a thing | `../../containers/AI-RULES.md` | Ask AI on a container or script no profile matches | the thing's category and watch choice |
| Explain this thing | `explain-thing.md` | the owner asks "what is this?" on a found thing | the owner's understanding; later the recovery doc |
| Help with a gap | `gap-help.md` | the owner asks for help on a Gaps card | the owner's next step; closes gaps |
| Explain an alert | `explain-alert.md` | the owner asks about a failed or can't-check line, or an alert | the owner's next step |

Every job has test examples in `../tests/<job>/` (rule A5).

## Shared by every job

**Read-only commands.** A job that gives commands may only give ones that start with one of these. The
helper drops any other command line from the answer and tells the owner it did.

```
cat  ls  head  tail  grep  find  stat  df  du  free  uptime  ping  ip addr  ip route
docker ps  docker logs  docker inspect  docker stats --no-stream  docker network ls  docker network inspect
docker exec <name> cat   docker exec <name> ls
docker exec <helper> hh-watch check   docker exec <helper> cat   docker exec <helper> curl -s
curl -s  (no -X, -d, --data or -T)
```

**Words that drop an answer.** An answer is thrown out if a step or command contains: `rm `, `rmdir`,
`prune`, `mkfs`, `dd `, `format`, `wipe`, `chmod 777`, `--privileged`, `docker.sock`, `port forward`,
`disable`, `turn off`, `-X POST`, `-X PUT`, `-X DELETE`. The owner is told why, in plain words.

**Names must be real.** Every name in `evidence`, `depends_on`, `related` and `uses` must appear in the facts.
