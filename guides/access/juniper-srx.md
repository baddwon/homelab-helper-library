# Read-only access: Juniper SRX (Junos)

Result: the same read-only SSH user as the Juniper switch guide ([juniper.md](juniper.md)): a login class with
only `view` and `view-configuration`, so it can run show commands and read the configuration without secrets.

## Steps (configuration mode)
```text
set system login class hh-readonly permissions [ view view-configuration ]
set system login user homelab-helper class hh-readonly
set system login user homelab-helper authentication ssh-ed25519 "<public key line>"
commit
```
The built-in `operator` class is not read-only (it can clear and reset), so use your own class.

## Test
Log in as `homelab-helper`: `show configuration security policies | display set` works; `configure` is refused.

## Remove
`delete system login user homelab-helper`, `delete system login class hh-readonly`, `commit`.

## Sources
- Juniper, Login classes - https://www.juniper.net/documentation/us/en/software/junos/user-access/topics/topic-map/junos-os-login-class.html
