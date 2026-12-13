# Read-only access: TrueNAS SCALE

Result: an API key for a user whose group has the built-in **Read-Only Administrator** privilege
("Allows the user to view settings but not make changes in the UI"). TrueNAS 24.04 or newer.

## Steps (web UI)

1. **Credentials > Groups > Add.** Name it `homelab-helper-ro`. In **Privileges** pick **Read-Only Administrator**. Do NOT allow any sudo commands. Save.
2. **Credentials > Users > Add.** Username `homelab-helper`, primary or auxiliary group `homelab-helper-ro`. Tick **Disable Password** (the key is the only way in). Save.
3. Select the new user row, then **Add API Key**. Name it `homelab-helper`. Optional: clear **Non-expiring** and set an expiry date. Save and copy the key: it is shown once.
4. Paste the key into Homelab Helper setup.

Never edit the built-in privileges themselves; TrueNAS warns this can lock you out of the UI.

## Test

Log in to the UI as an admin, open **Credentials > Users**, and check that the user shows the
`homelab-helper-ro` group and an API key. Homelab Helper's setup also tests the key and reports what it can read.

## Remove

Delete the API key (**User API Keys > Delete**), then delete the user and the group.

## Sources
- TrueNAS docs: Using Administrator Logins, Managing Users (Setting Up and Using API Keys), Managing Local Groups (library source `truenas`, branch 25.10) - https://github.com/truenas/documentation
