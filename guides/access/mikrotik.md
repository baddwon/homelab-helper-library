# Read-only access: MikroTik (RouterOS 7)

Result: a user in a group that can read through the REST API and change nothing.

## Steps (terminal on the router)
```text
/user group add name=hh-readonly policy=read,api,rest-api
/user add name=homelab-helper group=hh-readonly password="<a long random password>"
```
Leave out `sensitive`, so passwords and keys stay hidden from this user. The REST API needs HTTPS: check that
**IP > Services > www-ssl** is on with a certificate, and limit its *Available From* to the helper's address.

Give the username and password to Homelab Helper setup.

## Test
`GET https://<router>/rest/ip/firewall/filter` as `homelab-helper` answers; a `PATCH` or `PUT` is refused.

## Remove
```text
/user remove homelab-helper
/user group remove hh-readonly
```

## Sources
- MikroTik, REST API - https://manual.mikrotik.com/docs/developer-guides/rest-api
