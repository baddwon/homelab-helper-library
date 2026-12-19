# Read-only access: OPNsense

Result: an API key and secret for a user that can open only the pages the helper reads.

OPNsense privileges are per page. Some pages that show settings can also save them, so give only the pages
listed below. Homelab Helper only sends GET requests.

## Steps
1. **System > Access > Users > +**: user `homelab-helper`, a long random password, no shell.
2. Effective privileges: only **Status: Interfaces**, **Interfaces: Other Types: VLAN**, **Firewall: Rules**, **Firewall: NAT** and **Status: DHCP leases** (names can differ a little between versions).
3. Save, open the user again, and under **API keys** press **+**. A small text file with `key=` and `secret=` downloads once.
4. Give the key and the secret to Homelab Helper setup, then delete the downloaded file.

## Test
`curl -u KEY:SECRET https://<firewall>/api/core/firmware/status` should be refused (no Firmware page given). The rule list should answer.

## Remove
System > Access > Users > `homelab-helper` > delete the key, then the user.

## Sources
- OPNsense, Use the API - https://docs.opnsense.org/development/how-tos/api.html
