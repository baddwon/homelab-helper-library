# Read-only access: UniFi console / router (UDM, UDM Pro, UDM SE, UCG)

Result: a separate local admin on the console that can only view the Network application, and nothing else.
Homelab Helper never needs this to watch the router from outside (does it answer, is the internet up). It is
only for reading networks, firewall rules, port forwards and devices.

## How the helper recognises it (no login)

During the look the helper asks the gateway for its own front page once. A UniFi console answers with a
page titled **UniFi OS** (often after sending it to its login page), and usually with its own certificate.
Either one names "unifi", which picks this guide. If the page did not answer, the look says why (refused,
timed out) and gives one command to see it yourself.

## Steps (on the console's own page, UniFi OS 4 and later)

1. Open the console's page and log in as the owner.
2. Left bar: **People** (older versions: **Admins**) > **Create New** > **Create New User**.
3. Name it `homelab-helper`. Tick **Admin**.
4. Choose a **local** account: tick **Restrict to local access only** (wording varies) and set a **Username** and a long **Password**.
   No cloud (UI account) invite, no email needed.
5. Untick **Use a Predefined Role**. Set **Network** to **View Only**. Set every other application
   (Protect, Access, Talk, Connect) to **None** or no access.
6. **Create**. Log in once as `homelab-helper` in a private browser window to finish the account.
7. Give the username and password to Homelab Helper: paste them in the setup page's router card, or on the server run this one command (the password is typed,
   never shown or saved in your shell history):

```
read -rsp 'UniFi password: ' p; printf '%s' "$p" | docker exec -i homelab-helper hh-secret set udm-login --for check-runner; unset p; echo
```

If your console only offers full admin, stop: Homelab Helper then watches the router from outside only and
never logs in.

## Test

Log in as `homelab-helper`: you see devices and settings, and every save button is missing or refused.

## Remove

People (or Admins) > `homelab-helper` > Remove. Then on the server:
`docker exec homelab-helper hh-secret remove udm-login`

## Not confirmed yet

Ubiquiti's own help page lists the roles but not every permission name, and menus move between versions.
The steps above follow Ubiquiti's "Adding Admins" page and a UniFi hosting provider's guide (both below).
Tell us if your console's words differ.

## Sources
- Ubiquiti, Adding Admins in UniFi - https://help.ui.com/hc/en-us/articles/28692158912279-Adding-Admins-in-UniFi
- Ubiquiti, UniFi Roles Explained - https://help.ui.com/hc/en-us/articles/1500011491541-UniFi-Roles-Explained-Admins-and-Users-Members
- UniHosted, Setting up administrators in UniFi OS - https://www.unihosted.com/blog/unifi-os-admins
