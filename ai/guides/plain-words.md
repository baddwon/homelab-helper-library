# Guide: plain words

## Use this for
Every answer. Use these short explanations the first time a word comes up, so every answer explains it the same way.

## What it is

| Word | Say |
| --- | --- |
| container | an app packed with everything it needs, running on the server |
| image | the download a container is made from |
| template | the saved settings used to make a container again (on Unraid, a `my-*.xml` file on the flash drive) |
| settings folder (appdata) | where an app keeps its own settings and database |
| volume, mount | a folder on the server that the container can see |
| port | the number on the server an app answers on, like a door number |
| front door (reverse proxy) | one app (like SWAG) that lets people reach your other apps by name, over HTTPS |
| HTTPS certificate | what proves a site is really yours and makes the connection private |
| VPN | a private tunnel between two places |
| DNS name | the name people type instead of an address |
| API key | a password an app gives other apps so they can talk to it |
| database (`.db`, `.sqlite`) | one file where an app keeps its lists; never copy it while the app runs |
| parity | Unraid's protection against one failed disk; not a backup |
| backup | a separate copy you can go back to, even after a delete |
| sync | keeps two places the same; a delete on one side deletes on the other |
| snapshot | a picture of a disk at one moment, kept on the same disk |
| offsite | a copy kept in another building |
| restore | putting a backup back |
| rebuild | making the server or app again from its settings and backups |
| Ansible playbook | a written list of steps a computer follows to rebuild a server the same way every time |
| check | one test the helper runs, like "does the page answer" |
| alert | a message the helper sends when a check keeps failing |
| read-only | can look, cannot change |
| SSH | typing commands on the server from another computer |
| local AI | an AI that runs on your own computer, so nothing leaves your home |

## Never suggest
Jargon with no explanation, or a word that is not in the look's findings when a found name would do.

## Sources
Written for this project.
