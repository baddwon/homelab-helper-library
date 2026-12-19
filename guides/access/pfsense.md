# Read-only access: pfSense

Result: a REST API key for a user that may only read.

pfSense has no API of its own. The free REST API package (pfrest) adds one. It is a third-party add-on:
install it only if you are happy to keep it updated.

## Steps
1. Install the REST API package from its project page (pfrest.org), following its install guide.
2. **System > User Manager > Users > Add**: user `homelab-helper`, a long random password.
3. Give that user only the REST API *read* (GET) privileges for interfaces, firewall rules, NAT port forwards and DHCP leases. Nothing that creates, changes or deletes.
4. **System > REST API > Keys**: make a key for `homelab-helper` and give it to Homelab Helper setup.

If you don't want the package, choose "no login" in setup: the helper then only checks that the firewall answers.

## Test
Ask the firewall-rule list with the key: it should answer. Try to change something with the same key: it should be refused.

## Remove
Delete the key and the user; uninstall the package if nothing else uses it.

## Sources
- pfSense REST API package - https://pfrest.org/
