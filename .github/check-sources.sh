#!/usr/bin/env bash
# check-sources.sh: every .source must name a reachable git repo + branch, and its pull= must find files.
set -u
fail=0
for f in $(find platform runtime publisher app -name '*.source' | sort); do
  get() { sed -n "s/^$1 *= *//p" "$f" | head -1; }
  name=$(get name); url=$(get url); branch=$(get branch); pull=$(get pull); kind=$(get kind)
  for k in name title covers kind url branch pull; do [ -n "$(get $k)" ] || { echo "FAIL $f: missing $k"; fail=1; continue 2; }; done
  [ "$name.source" = "$(basename "$f")" ] || { echo "FAIL $f: name must match file name"; fail=1; continue; }
  [ "$kind" = git ] || { echo "FAIL $f: only kind = git is supported"; fail=1; continue; }
  case "$url" in https://*) ;; *) echo "FAIL $f: url must be https"; fail=1; continue;; esac
  d=$(mktemp -d)
  if ! git clone -q --depth 1 --filter=blob:none --no-checkout -b "$branch" "$url" "$d/r" 2>/dev/null; then
    echo "FAIL $f: cannot clone $url branch $branch"; fail=1; rm -rf "$d"; continue
  fi
  echo "$pull" | tr ',' '\n' | sed 's/^ *//; s/ *$//' | git -C "$d/r" sparse-checkout set --no-cone --stdin
  git -C "$d/r" checkout -q 2>/dev/null
  n=$(find "$d/r" -type f -not -path '*/.git/*' | wc -l)
  size=$(du -sm --exclude=.git "$d/r" | cut -f1)
  if [ "$n" -eq 0 ]; then echo "FAIL $f: pull = finds no files"; fail=1
  elif [ "$size" -gt 50 ]; then echo "FAIL $f: pulls ${size} MB (keep it under 50 MB)"; fail=1
  else echo "ok   $f: $n files, ${size} MB"; fi
  rm -rf "$d"
done
exit $fail
