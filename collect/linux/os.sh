#!/bin/sh
# os.sh (any Linux): the running kernel. Platform collectors (such as unraid/os.sh) add the system and version.
# Reads: $PROC. Checked on: Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
PROC=${PROC:-/proc}
sec kernel
kv release "$(first "$PROC/sys/kernel/osrelease")"
kv arch "$(uname -m)"
exit 0
