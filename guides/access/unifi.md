# Read-only access: UniFi console / router

Result: a separate local admin on the console, limited to viewing the Network application.

Not fully confirmed in Ubiquiti's help pages: the role article lists Owner, Super Admin and Hotspot Operator,
and the per-application permission names (such as View Only) are set when adding the admin but are not
listed by name. Use the most limited Network permission your console offers.

## Steps (local console, Network application)

1. **Admins** (left bar) > **+**.
2. Name `homelab-helper`; set it up as a local account with a password.
3. Turn **Remote Management** off (local access only).
4. Network permission: the lowest view-only level offered. No access to other applications (Protect, Access, Talk).
5. Save, then log in once as that admin to finish the account.
6. Give the username and password to Homelab Helper setup.

If your console only offers full admin, stop and say so in setup: Homelab Helper then watches the router
from outside only (does it answer, internet up) and never logs in.

## Test

Log in as `homelab-helper`: you should see devices and settings, and every save button should be missing or refused.

## Remove

Admins > `homelab-helper` > Remove.

## Sources
- Ubiquiti, Adding Admins in UniFi - https://help.ui.com/hc/en-us/articles/28692158912279-Adding-Admins-in-UniFi
- Ubiquiti, UniFi Roles Explained - https://help.ui.com/hc/en-us/articles/1500011491541-UniFi-Roles-Explained-Admins-and-Users-Members
