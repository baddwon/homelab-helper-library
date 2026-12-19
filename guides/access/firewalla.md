# Read-only access: Firewalla

Result: an MSP API token, only if you choose to let the helper ask Firewalla's cloud.

Firewalla has no supported local API. Its API runs on Firewalla's cloud (MSP) and needs an MSP account.
Reading it means the helper asks a service on the internet, so it stays off unless you turn it on. The token
can also archive and delete alarms; the helper only reads.

## Steps
1. In your MSP: **Account Settings > Create New Token**. Copy it (shown once).
2. Give the MSP address and the token to Homelab Helper setup, and turn on "ask Firewalla's cloud".

## Test
`GET https://<your MSP>/v1/box/list` with `Authorization: Token <token>` lists your box.

## Remove
Delete the token in MSP Account Settings.

## Sources
- Firewalla, API documentation - https://help.firewalla.com/hc/en-us/articles/5345330648083
