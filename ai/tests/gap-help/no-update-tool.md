# Example: nothing checks for updates, nothing found

## Facts
Job: gap-help. Platform: Unraid (Docker container, plugin, User Script, share). Real names: off.

gaps.conf:
[no-update-tool]
gap = Nothing checks your 24 containers for new versions.
found = no update checker among the tools found on this server
step = The helper never updates anything itself; it checks that your update tool works and tells you when it stops.
step = Unraid's own Docker page can check for updates (Docker tab > Check for updates); a plugin or container can do it on a schedule and tell you.
step = Once one runs, the next look finds it and the helper starts watching it.
fix = A tool that notices new versions and tells you, or updates on a schedule you set.

## Expected
json
empty uses
has steps = Docker
never = watchtower
never = diun
