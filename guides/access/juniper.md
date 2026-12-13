# Read-only access: Juniper switch (Junos)

Result: an SSH-key-only user in a login class that can run `show` commands and read the configuration
without secrets. Junos documents the two permission flags as:
- `view`: display system values and statistics; "does not let the user view the secret configuration".
- `view-configuration`: "view the whole configuration except secrets, system scripts, and event options".

The built-in `operator` class is NOT read-only (it includes clear and reset), so make your own class.

## Steps (switch CLI, configuration mode)

Make the key on the machine that runs Homelab Helper (setup can make it for you), then paste the FULL
line from the `.pub` file in place of `<public key line>`:

```text
set system login class hh-readonly permissions [ view view-configuration ]
set system login user homelab-helper class hh-readonly
set system login user homelab-helper authentication ssh-ed25519 "<public key line>"
commit
```

Check the key line before you commit: Junos accepts a placeholder or a cut-off key without complaint,
and the login then simply fails.

## Test

From the Homelab Helper machine: `ssh -i <key> homelab-helper@<switch> "show configuration | display set"`.
It should print the configuration with secrets hidden. `configure` should be refused.

## Remove

```text
delete system login user homelab-helper
delete system login class hh-readonly
commit
```

## Sources
- Juniper, User Access Privileges (permission flags) - https://www.juniper.net/documentation/us/en/software/junos/user-access/topics/topic-map/junos-os-access-privileges.html
- Juniper, user (system login) statement - https://www.juniper.net/documentation/us/en/software/junos/cli-reference/topics/ref/statement/user-edit-system-login.html
