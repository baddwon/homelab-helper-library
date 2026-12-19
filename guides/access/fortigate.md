# Read-only access: FortiGate (FortiOS)

Result: a REST API administrator with a read-only admin profile, allowed only from the helper's address.

## Steps (as a super_admin)
1. **System > Admin Profiles > Create New**: `hh-readonly`, set **Network** and **Firewall** (and **System** if offered) to **Read**, everything else to **None**.
2. **System > Administrators > Create New > REST API Admin**: `homelab-helper`, profile `hh-readonly`, **Trusted Hosts** = the helper's address only.
3. Copy the token (shown once) and give it to Homelab Helper setup.

## Test
`GET /api/v2/cmdb/firewall/policy` with `Authorization: Bearer <token>` answers; a `PUT` is refused.

## Remove
Delete the REST API admin, then the profile.

## Sources
- Fortinet, REST API administrator - https://docs.fortinet.com/document/fortigate/7.4.0/administration-guide/399023
