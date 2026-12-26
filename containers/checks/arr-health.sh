#!/usr/bin/env bash
# arr-health.sh: does the app's own health list (System > Health) show any errors? For apps that keep one at
# /api/<version>/health (TV, film, music, book and indexer managers).
# Read-only: one GET request, with the API key the app keeps in its config.xml, sent in a header on standard input
# (never on a command line, in a file or in the environment).
# Variables:
#   URL           the app's address, e.g. http://192.0.2.10:8989 (the helper fills it from the container)
#   KEY_FILE      the app's config.xml, or a file holding only the API key
#   HH_OPTIONS    from the profile's check line: version=v3 (default) or v1; ignore=TEXT[,TEXT] - errors whose
#                 text contains any of these are not problems (write a space as %20)
#   DRY_RUN=1     show what would run
# Output: "ok|fail health <message>". Warnings in the list are shown as ok lines, never as problems.
# Exit 1 when it finds errors, 2 when it cannot run.
set -u
for v in URL KEY_FILE; do [[ -n "${!v:-}" ]] || { echo "cant health $v is not set"; exit 2; }; done
[[ "$URL" =~ ^https?://[A-Za-z0-9.:_-]+(/[A-Za-z0-9._/-]*)?$ ]] || { echo "cant health URL must look like http://<address>:<port>"; exit 2; }
URL=${URL%/}
ver=v3 ignore=""
for o in ${HH_OPTIONS:-}; do case "$o" in version=v1|version=v3) ver=${o#version=} ;; ignore=*) ignore=${o#ignore=}; ignore=${ignore//%20/ } ;; esac; done
if [[ "${DRY_RUN:-0}" == 1 ]]; then
    echo "ok health dry run: would read the API key from $KEY_FILE"
    echo "ok health dry run: would GET $URL/api/$ver/health and list its errors${ignore:+, leaving out: $ignore}"
    exit 0
fi
for t in jq curl; do command -v "$t" >/dev/null || { echo "cant health $t is needed"; exit 2; }; done
[[ -r "$KEY_FILE" ]] || { echo "cant health cannot read KEY_FILE"; exit 2; }
key=$(sed -n 's:.*<ApiKey>\([^<]*\)</ApiKey>.*:\1:p' "$KEY_FILE" | head -1)
[[ -n "$key" ]] || key=$(head -c 200 "$KEY_FILE" | tr -d ' \r\n')
[[ "$key" =~ ^[A-Za-z0-9]{8,}$ ]] || { echo "cant health no API key found in KEY_FILE"; exit 2; }
body=$(printf 'url = "%s/api/%s/health"\nheader = "X-Api-Key: %s"\n' "$URL" "$ver" "$key" | curl -s --connect-timeout 5 --max-time 15 -w '\n%{http_code}' --config - 2>/dev/null)
key=""
code=${body##*$'\n'}; body=${body%$'\n'*}
case "$code" in
    200) ;;
    401|403) echo "fail health the app refused the API key from KEY_FILE"; exit 1 ;;
    000|"") echo "fail health the app is not answering"; exit 1 ;;
    *) echo "fail health the app answered with an error ($code)"; exit 1 ;;
esac
jq -e 'type == "array"' <<< "$body" >/dev/null 2>&1 || { echo "fail health the answer was not a health list"; exit 1; }
errs=$(jq -r --arg ign "$ignore" '($ign | split(",") | map(select(length > 0))) as $ig
    | [.[] | select(.type == "error") | .message | select(. as $m | $ig | any(. as $i | $m | contains($i)) | not)] | .[0:3] | .[]' <<< "$body")
warns=$(jq -r '[.[] | select(.type == "warning")] | length' <<< "$body")
if [[ -n "$errs" ]]; then
    while IFS= read -r e; do echo "fail health its own health list says: ${e:0:150}"; done <<< "$errs"
    exit 1
fi
echo "ok health no errors in its own health list$( ((warns > 0)) && echo " ($warns warning(s), shown in the app)")"
