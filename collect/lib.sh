# lib.sh: small read-only helpers every collector loads with `. "$COLLECT/lib.sh"`.
# Collectors print plain lines to standard output and nothing else: the helper saves that output.
# They read; they never write, delete, run services or reach the network (see README.md).

# sec NAME: start a section
sec() { printf '\n[%s]\n' "$1"; }
# kv KEY VALUE: one "key = value" line; nothing when VALUE is empty
kv() { [ -n "$2" ] && printf '%s = %s\n' "$1" "$2"; return 0; }
# first FILE: first line of a file, without the Windows line end
first() { [ -r "$1" ] && head -n 1 "$1" | tr -d '\r'; return 0; }
# ini FILE KEY: the value of KEY="value" (quotes and line ends removed); the first match
ini() {
    [ -r "$1" ] || return 0
    awk -v k="$2" 'index($0, k "=") == 1 { v = substr($0, length(k) + 2); gsub(/\r/, "", v); gsub(/^"|"$/, "", v); print v; exit }' "$1"
}
# inirows FILE: "section<TAB>key<TAB>value" for every KEY="value" line ("-" when there is no section yet)
inirows() {
    [ -r "$1" ] || return 0
    awk 'BEGIN { s = "-" }
        { gsub(/\r/, "") }
        /^\[/ { s = $0; gsub(/^\[|\][^]]*$/, "", s); gsub(/"/, "", s); next }
        /^[A-Za-z0-9_.:-]+(\[[0-9]+(,[0-9]+)?\])?=/ { i = index($0, "="); k = substr($0, 1, i - 1); v = substr($0, i + 1); gsub(/^"|"$/, "", v); print s "\t" k "\t" v }' "$1"
}
# fp TEXT: a short one-way fingerprint (8 characters), used in place of serial numbers
fp() { printf '%s' "$1" | sha256sum | cut -c1-8; }
# SECRET_RE: a setting's name (in capitals) that says it holds a secret: one of these words anywhere in it, or PW as
# a word of its own (WEBUI_PW). When unsure, hide. PLAIN_RE: the few plain names that would match anyway (AUTHOR,
# DOCKER_AUTHORING_MODE, ROOT-KEYS, PASSTHROUGH, KEYBOARD ...); they are taken out of the name before the test.
# The look (helper/look/things.go secretName, plainName) and containers.sh use these same two.
SECRET_RE='KEY|TOKEN|PASS|SECRET|PWD|AUTH|CRED|PRIVATE|COOKIE|SALT|SESSION|PSK|(^|[^A-Z0-9])PW([^A-Z]|$)'
PLAIN_RE='(^|[^A-Z0-9])(AUTHOR|AUTHORS|AUTHORING|AUTHMETHOD|PASSTHROUGH|PASSTHRU|KEYBOARD|KEYMAP|KEYMAPS|ROOT-KEYS)($|[^A-Z0-9])'
# secretish KEY: true when a setting's name says it holds a secret; its value is never printed
secretish() { printf '%s' "$1" | tr 'a-z' 'A-Z' | sed -E "s/$PLAIN_RE/ /g" | grep -Eq "$SECRET_RE"; }
# hideargs: copies command lines from standard input; a line with anything secret-looking in it keeps only its
# first word: "mysql (arguments hidden)". (Long codes count only when they hold letters and digits.)
hideargs() {
    awk -v re="$SECRET_RE" -v plain="$PLAIN_RE" -v looks="$LOOKS_SECRET_RE" '
        function longcode(x,   n, w, i) { n = split(x, w, /[^A-Za-z0-9+\/=_-]+/)
            for (i = 1; i <= n; i++) if (length(w[i]) >= 24 && w[i] ~ /[0-9]/ && w[i] ~ /[A-Za-z]/ && w[i] !~ /^\//) return 1
            return 0 }
        { u = toupper($0); gsub(plain, " ", u)
          if (u ~ re || $0 ~ /:\/\/[^\/@ ]+@/ || $0 ~ /(^| )-u +[^ ]+:/ || $0 ~ /(^| )-p[^ -]/ || $0 ~ /\/bot[0-9]+:/ || longcode($0)) {
              f = $0; sub(/^[ \t]+/, "", f); sub(/[ \t].*/, "", f)
              # the first word can be the secret itself: NAME=value keeps NAME, an address is hidden whole
              if (f ~ /:\/\//) f = "(address hidden)"; else if (f ~ /=/) sub(/=.*/, "=", f)
              print f " (arguments hidden)" }
          else print }'
}
# secretvalue VALUE: true when a value looks like a secret by itself: a login inside an address, or a long random
# code (24 or more letters and digits, both kinds, not a path). The same rule as the look's things files.
secretvalue() {
    case $1 in *://*@*) printf '%s' "$1" | grep -q '://[^/@ ]*@' && return 0 ;; esac
    printf '%s' "$1" | grep -Eq '/bot[0-9]+:' && return 0
    case $1 in /*) return 1 ;; esac
    printf '%s' "$1" | grep -Eq '^[A-Za-z0-9+/=_-]{24,}$' && printf '%s' "$1" | grep -q '[0-9]' && printf '%s' "$1" | grep -q '[A-Za-z]'
}
# value KEY VALUE: VALUE, or "(value hidden)" when KEY names a secret or VALUE looks like one
value() { if secretish "$1" || secretvalue "$2"; then printf '(value hidden)'; else printf '%s' "$2"; fi; }
