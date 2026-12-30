#!/usr/bin/env bash
# Rewrites the CURRENT-WORK block of README.md from the activity endpoint.
# Only repositories explicitly reported as public are listed.
set -euo pipefail

url="${ACTIVITY_URL:-https://nendpoints.cuevaneander.tech/api/activity}"
readme="${1:-README.md}"

grep -q '<!-- CURRENT-WORK:START -->' "$readme"
grep -q '<!-- CURRENT-WORK:END -->' "$readme"

json=$(curl -fsS --max-time 30 "$url")

# The endpoint answers 200 with "error" when GitHub fails: keep the old block.
if ! jq -e '.error != true and (.items | type == "array")' <<<"$json" >/dev/null; then
  echo "Activity unavailable, README left unchanged" >&2
  exit 0
fi

block=$(jq -r '
  .items[]
  | select(.private == false)
  | "- [\(.name)](https://github.com/\(.repo)): \(.title | sub("^Epic: *"; "") | gsub("[\\[\\]<>]"; ""))"
' <<<"$json")

[ -n "$block" ] || { echo "No public activity, README left unchanged" >&2; exit 0; }

tmp=$(mktemp)
BLOCK="$block" awk '
  /<!-- CURRENT-WORK:START -->/ { print; print ENVIRON["BLOCK"]; skip = 1; next }
  /<!-- CURRENT-WORK:END -->/ { skip = 0 }
  !skip
' "$readme" >"$tmp"
cat "$tmp" >"$readme"
rm -f "$tmp"
