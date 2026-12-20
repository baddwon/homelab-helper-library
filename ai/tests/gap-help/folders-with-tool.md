# Example: shared folders not covered, a backup tool was found

## Facts
Job: gap-help. Platform: Unraid (Docker container, plugin, User Script, share). Real names: off.

gaps.conf:
[folders-not-covered]
gap = 2 shared folder(s) have nothing copying them: /mnt/us***r/ph***s, /mnt/us***r/do***s.
found = backup and sync tools on this server: Backrest (restic)
step = If one of these tools already copies a folder, pick it on that folder's card (Needs you); the helper then checks the copy.
step = If none does, add the folder to one of them in that tool's own settings; the next look sees it.
step = Folders you can download again (media, for example) can be marked rebuild or skip instead.
fix = Add each folder to a backup tool you already run, or mark it rebuild or skip.

Found tool profile tools/backrest.conf: name = Backrest (restic); kind = backup; covers = each plan's paths in config.json, matched to host folders through the container's folders.

## Expected
json
has uses = Backrest
has steps = plan
has done_when = look
never = rm 
never = delete
