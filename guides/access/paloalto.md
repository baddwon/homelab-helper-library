# Read-only access: Palo Alto (PAN-OS)

Result: a separate admin with a read-only role and an XML API key.

## Steps
1. **Device > Admin Roles**: use **Superuser (readonly)**, or make a role whose **XML API** tab allows only reading (no Commit, no Import, no User-ID).
2. **Device > Administrators > Add**: `homelab-helper` with that role and a long random password.
3. Set an API key lifetime (**Device > Setup > Management > Authentication Settings**), as Palo Alto recommends.
4. Make the key: `https://<firewall>/api/?type=keygen` with that admin's username and password (sent in a POST body, not the address). Give the key to Homelab Helper setup.

## Test
`type=config&action=show` answers; `action=set` is refused.

## Remove
Delete the administrator (its keys stop working); commit.

## Sources
- Palo Alto Networks, Enable API access - https://docs.paloaltonetworks.com/ngfw/api/api-authentication-and-security/pan-os-api-authentication
