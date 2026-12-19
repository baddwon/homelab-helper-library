# Read-only access: TP-Link Omada

Result: an Open API credential (client mode) with the most limited role, for the sites the helper watches.

## Steps (controller, Global View)
1. **Settings > Platform Integration > Open API > Add New Credential**.
2. Mode **Client**. Role: the most limited (viewer) role offered. Sites: only the ones the helper should see.
3. Apply, then copy the **Client Secret** at once (it is shown only once). Note the Client ID, the Omada ID and the interface address from **View**.
4. Give them to Homelab Helper setup.

## Test
The token request and a site list should answer; any change should be refused for a viewer role.

## Remove
Open API > delete the credential.

## Sources
- TP-Link, How to Access and Use Open API in Omada Controller - https://support.omadanetworks.com/en/document/139218/
