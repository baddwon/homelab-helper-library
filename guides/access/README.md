# Read-only access how-tos

One page per kind of device or app: how to make an account that can LOOK but not change anything, how to test it,
and how to take it away again. Each page is written from the vendor's own documentation (linked at the
bottom of the page) and says when a step could not be confirmed there.

## Simplest way first

Homelab Helper only asks for access when nothing simpler gets the answer. In this order:

1. **A file it can already read.** If the answer is in a config file at a known path (an app's settings,
   a container template, the platform's own state files), it reads the file from the read-only folders you mapped.
   No account, no API.
2. **A check that needs no login.** Does the port answer, does the app's health page (`/ping`, `/identity`,
   a status page that needs no login) say OK.
3. **A key that is already in a file it can read** (many apps keep their API key in their settings folder). It asks you
   once before using it. Nothing new is created.
4. **A read-only account** on the device, using the pages below. Only for what 1 to 3 cannot see
   (a switch's config, a router's settings, a hypervisor's guests).
5. **Write access**, per feature, only when you chose a feature that needs it.

## Same rules everywhere
- One account just for Homelab Helper, never your own login. Easy to spot, easy to remove.
- Read-only first. Write access only when a feature you chose needs it, and that feature's page says why.
- Keys and passwords go into Homelab Helper's setup only. They are stored in `/config/secrets/`, one file
  per device, and never shown again or sent to any AI.

## Pages

Each page is named after the product it covers. Every page has the same parts: what read-only means on
that device, how to make the account, how to test it, how to remove it, and the vendor pages it is based on.

| Kind | What the account can see |
| --- | --- |
| Hypervisor host | guests, storage and backup jobs, without changing them |
| NAS operating system | pools, shares, tasks and alerts |
| Network switch | the configuration and port state |
| Router or gateway | devices, internet status and VPN state |
| Apps | their own status through the key they already keep |

To add a device, copy a page, keep its parts, and link the vendor's own documentation.
