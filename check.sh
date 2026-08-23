#!/usr/bin/env bash
# Assert every target in targets.txt returns the status it is supposed to.
# Exits non-zero if any target fails, which turns the workflow run red and
# sends the usual GitHub failure notification.
set -uo pipefail

TARGETS="${1:-targets.txt}"
TIMEOUT="${TIMEOUT:-20}"
RETRIES="${RETRIES:-1}"   # one retry, so a single blip does not page anyone

fail=0
pass=0

probe() {
  # Prints the status code. No -L: a redirect is a result to assert, not to follow.
  curl -s -o "$body" -w '%{http_code}' --max-time "$TIMEOUT" "$1"
}

body="$(mktemp)"
trap 'rm -f "$body"' EXIT

printf '%-6s %-58s %s\n' 'WANT' 'URL' 'GOT'
printf '%-6s %-58s %s\n' '----' '---' '---'

while read -r want url extra; do
  case "${want:-}" in ''|'#'*) continue ;; esac

  got="$(probe "$url")"
  attempt=0
  while [ "$got" != "$want" ] && [ "$attempt" -lt "$RETRIES" ]; do
    attempt=$((attempt + 1))
    sleep 3
    got="$(probe "$url")"
  done

  note=""
  if [ "$got" = "$want" ]; then
    # A 200 with nothing in it is a dead endpoint dressed as a live one.
    case "$want" in
      2*) [ -s "$body" ] || got="$got with an empty body" ;;
    esac
    case "${extra:-}" in
      json)
        jq empty "$body" 2>/dev/null || got="$got but body is not JSON" ;;
      has:*)
        # For hosts that answer 200 whatever you ask for, the body is the only
        # signal. Softr does this: app.civictech.guide serves its own
        # "Page not found" page with a 200 on any unknown path.
        want_text="${extra#has:}"
        grep -qF -- "$want_text" "$body" \
          || got="$got but body is missing \"$want_text\"" ;;
      '') ;;
      *)
        got="unknown assertion \"${extra}\" in targets file" ;;
    esac
  fi

  if [ "$got" = "$want" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    note=" <-- FAIL"
  fi
  printf '%-6s %-58s %s%s\n' "$want" "$url" "$got" "$note"
done < "$TARGETS"

echo
echo "$pass passed, $fail failed."
[ "$fail" -eq 0 ]
