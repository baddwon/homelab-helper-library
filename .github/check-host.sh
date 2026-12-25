#!/bin/bash
# check-host.sh: the host script parses, and the fingerprint in its README is the script's own.
cd "$(dirname "$0")/.." || exit 1
for f in host/*.sh; do bash -n "$f" || exit 1; done
sum=$(sha256sum host/hh-host.sh | cut -d' ' -f1)
grep -q "^echo \"$sum  /tmp/hh-host.sh\"" host/README.md || { echo "host/README.md: the fingerprint should be $sum"; exit 1; }
[ "$(grep -c '^#>> job ' host/hh-host.sh)" = "$(grep -c '^#<< job ' host/hh-host.sh)" ] || { echo "hh-host.sh: a job has no end mark"; exit 1; }
echo "host script: fine"
