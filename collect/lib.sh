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
        /^[A-Za-z0-9_.:-]+(\[[0-9]+\])?=/ { i = index($0, "="); k = substr($0, 1, i - 1); v = substr($0, i + 1); gsub(/^"|"$/, "", v); print s "\t" k "\t" v }' "$1"
}
# fp TEXT: a short one-way fingerprint (8 characters), used in place of serial numbers
fp() { printf '%s' "$1" | sha256sum | cut -c1-8; }
# secretish KEY: true when a setting's name says it holds a secret; its value is never printed
secretish() {
    case $(printf '%s' "$1" | tr 'a-z' 'A-Z') in
        *PASS*|*SECRET*|*TOKEN*|*KEY*|*PSK*|*PRIVATE*|*CRED*|*AUTH*|*COOKIE*|*SALT*) return 0 ;;
    esac
    return 1
}
# value KEY VALUE: VALUE, or "(value hidden)" when KEY names a secret
value() { if secretish "$1"; then printf '(value hidden)'; else printf '%s' "$2"; fi; }
