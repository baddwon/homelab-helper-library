# CrowdSec: a read-only key for "Blocked addresses"

The monitor page can list the addresses CrowdSec is blocking. It needs a **bouncer key**. CrowdSec's own docs say
bouncer calls are limited to the `/decisions` path and can only read: a bouncer key cannot add or remove a ban
(source: https://docs.crowdsec.net/docs/local_api/bouncers, checked 2026-12-25). The helper never bans or unbans.

## Make the key (on the server, over SSH)

```
docker exec crowdsec cscli bouncers add homelab-helper
```

Use your CrowdSec container's name if it is not `crowdsec`. CrowdSec prints the key once.

## Give it to the helper

Setup page, Settings, **CrowdSec blocked addresses**: paste the key and Save. It goes into the helper's encrypted
secrets store, given only to the check runner, and the check runner hands it to the one CrowdSec check script on its
standard input. It is never shown again or written to a log.

## Take it back

```
docker exec crowdsec cscli bouncers delete homelab-helper
```

Then press Remove on the same card. The list stops; nothing else changes.
