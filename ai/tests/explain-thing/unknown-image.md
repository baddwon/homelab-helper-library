# Example: a container with no profile

## Facts
Job: explain-thing. Real names: off.

things/tinytool.conf:
[tinytool]
kind = container
name = tinytool
image = example/tinytool:1.2
running = yes
mount = /mnt/us***r/appdata/tinytool -> /data
port = 8099 -> 8080/tcp
setting = API_TOKEN = {secret:api-token}

Profile: generic.conf (no app profile matched).

now.txt:
tinytool | Container running | running | ok | 2026-01-01 08:00 | 0/2 | 2026-01-01 09:00 | - | - | -

## Expected
json
same thing = tinytool
has unknown = profile
empty depends_on
has worth_knowing = template
never = {secret
