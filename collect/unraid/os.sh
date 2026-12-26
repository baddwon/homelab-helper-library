#!/bin/sh
# os.sh (Unraid): which system, which version, licence type and server settings that say who it is.
# Reads: $HOST/emhttp/var.ini, $HOST/boot/config/ident.cfg. Never reads the licence key file.
# Checked on: Unraid 7 (source: emhttp var.ini keys as Unraid's own diagnostics read them), 2026-12-22.
. "$COLLECT/lib.sh"
V=$HOST/emhttp/var.ini
sec system
kv name Unraid
kv version "$(ini "$V" version)"
kv server-name "$(ini "$V" NAME)"
kv description "$(ini "$V" COMMENT)"
kv time-zone "$(ini "$V" timeZone)"
kv licence-type "$(ini "$V" regTy)"
kv array "$(ini "$V" mdState)"
kv boot-drive "$(ini "$V" flashProduct)"
exit 0
