# Read-only access: home routers without an API (TP-Link Archer and Deco, NETGEAR Nighthawk and Orbi)

Result: nothing to set up. These routers have no supported way to read their settings, so Homelab Helper
never logs in. It only checks that the router answers and that the internet works.

What you can still do in setup:
- list any port forwards you made, so Monitoring can test them from outside;
- list any separate networks (guest network, IoT network) the helper should know about;
- save the router's own backup file after each change (its web page, under Backup).

Unofficial tools exist for some models, but they need the full admin password, so the helper does not use them.

## Sources
- TP-Link support - https://www.tp-link.com/support/
- NETGEAR support - https://www.netgear.com/support/
