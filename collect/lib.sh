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
# SECRET_RE: a setting's name (in capitals) that says it holds a secret. Whole words only: API_KEY, DB_PASSWORD,
# WIREGUARD_PRIVATE_KEY, MYTOKEN, SESSIONID are secret; AUTHOR, DOCKER_AUTHORING_MODE, ROOT-KEYS, PASSTHROUGH are not.
# The look (helper/look/things.go secretName) and containers.sh use this same rule.
SECRET_RE='(^|[^A-Z0-9])[A-Z0-9]*(KEY|TOKEN|PASS|PASSWORD|PASSWD|PASSPHRASE|SECRET|PWD|AUTH|CRED|CREDS|CREDENTIAL|CREDENTIALS|PRIVATE|COOKIE|SALT|SESSION|PSK)($|[^A-Z0-9])|(^|[^A-Z0-9])(PASSW|PASSP|TOKEN|SECRET|PRIVATE|COOKIE|CRED|SESSION|AUTHORIZ|APIKEY)'
# secretish KEY: true when a setting's name says it holds a secret; its value is never printed
secretish() { printf '%s' "$1" | tr 'a-z' 'A-Z' | grep -Eq "$SECRET_RE"; }
# hideargs: copies a command line from standard input, with the value after a secret-named option hidden:
# --password=x, --token x, -e DB_PASS=x and DB_PASS=x all become "(value hidden)".
hideargs() {
    awk -v re="$SECRET_RE" '{
        n = split($0, w, " "); out = ""; hide = 0
        for (i = 1; i <= n; i++) {
            x = w[i]
            if (hide) { x = "(value hidden)"; hide = 0 }
            else if (x ~ /^-*[A-Za-z0-9_.-]+=/) { k = x; sub(/=.*/, "", k); p = k; sub(/^-*/, "", p)
                if (toupper(p) ~ re) x = k "=(value hidden)" }
            else if (x ~ /^--?[A-Za-z0-9_.-]+$/) { p = x; sub(/^-*/, "", p); if (toupper(p) ~ re && i < n && w[i + 1] !~ /^-/) hide = 1 }
            out = out (i > 1 ? " " : "") x }
        print out }'
}
# secretvalue VALUE: true when a value looks like a secret by itself: a login inside an address, or a long random
# code (24 or more letters and digits, both kinds, not a path). The same rule as the look's things files.
secretvalue() {
    case $1 in *://*@*) printf '%s' "$1" | grep -q '://[^/@ ]*@' && return 0 ;; esac
    case $1 in /*) return 1 ;; esac
    printf '%s' "$1" | grep -Eq '^[A-Za-z0-9+/=_-]{24,}$' && printf '%s' "$1" | grep -q '[0-9]' && printf '%s' "$1" | grep -q '[A-Za-z]'
}
# value KEY VALUE: VALUE, or "(value hidden)" when KEY names a secret or VALUE looks like one
value() { if secretish "$1" || secretvalue "$2"; then printf '(value hidden)'; else printf '%s' "$2"; fi; }
