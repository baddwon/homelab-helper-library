# Read-only access: Proxmox VE

Result: an API token that can see the host, storage and every guest, and change nothing.
Proxmox calls this role `PVEAuditor` ("has read only access").

## Steps (host shell, as root)

```bash
pveum user add homelab-helper@pve -comment "Homelab Helper, read-only"
pveum acl modify / -user homelab-helper@pve -role PVEAuditor
pveum user token add homelab-helper@pve watch -privsep 1
pveum acl modify / -token 'homelab-helper@pve!watch' -role PVEAuditor
```

The third command prints the token secret ONCE. Paste the token id (`homelab-helper@pve!watch`) and the
secret into Homelab Helper setup. The user needs no password: it is only used through the token.

The same in the web UI: Datacenter > Permissions > Users (add), > API Tokens (add, keep "Privilege
Separation" ticked), > Permissions (add user and token at `/` with role PVEAuditor).

## Test

```bash
pveum user token permissions homelab-helper@pve watch
```
Every line should show only `.Audit` privileges.

## Remove

```bash
pveum user delete homelab-helper@pve
```
This removes the user and its tokens.

## Sources
- Proxmox VE admin guide, User Management: "Auditors" and "Limited API Token for Monitoring" (library source `proxmox`, file `pveum.adoc`) - https://github.com/proxmox/pve-docs
