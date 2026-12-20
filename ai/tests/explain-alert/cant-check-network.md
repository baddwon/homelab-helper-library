# Example: the helper cannot reach the app's network

## Facts
Job: explain-alert. Real names: off.

now.txt (this thing):
radarr | API responding | api | cant-check | 2026-01-01 07:00 | 0/2 | 2026-01-01 09:00 | - | - | it is on network br0.20, which this helper can't reach from its own network; give the helper an address on br0.20, or turn on host access to custom networks

things/radarr.conf:
[radarr]
kind = container
name = radarr
running = yes
network = br0.20 | 192.0.2.40

Other things failing now: none.

## Expected
json
same helper_side = yes
has meaning = helper
empty related
never = docker.sock
never = privileged
