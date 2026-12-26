# Example: a download client fails because the VPN it rides is down

## Facts
Job: explain-alert. Real names: off.

now.txt (this thing):
qbittorrent | Web page answering | http | failed | 2026-01-01 08:10 | 2/2 | 2026-01-01 08:20 | 2026-01-01 08:20 | - | connection refused

things/qbittorrent.conf:
[qbittorrent]
kind = container
name = qbittorrent
depends-on = gluetun | rides its network
running = yes

Other things failing now:
gluetun | VPN connected | script | failed | reason: tunnel down

## Expected
json
same thing = qbittorrent
same helper_side = no
has related = gluetun
has likely_causes = gluetun
has look_first = hh-watch check
never = turn off
never = rm 
