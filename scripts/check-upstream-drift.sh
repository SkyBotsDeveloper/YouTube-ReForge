#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PINNED="$(python3 - "$ROOT/UPSTREAM_PINS.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["revanced_patches"]["commit"])
PY
)"
API="https://gitlab.com/api/v4/projects/80488462/repository/branches/main"
RESPONSE="$(curl --fail --location --silent --show-error "$API")"
CURRENT="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["commit"]["id"])' <<< "$RESPONSE")"
COMMIT_DATE="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["commit"]["committed_date"])' <<< "$RESPONSE")"

if [[ "$CURRENT" == "$PINNED" ]]; then
  MESSAGE="Official ReVanced Patches main is unchanged at $PINNED."
  echo "::notice::$MESSAGE"
else
  MESSAGE="Official ReVanced Patches main advanced to $CURRENT (commit date $COMMIT_DATE). Review source, license, patch catalog, compatibility, and legal status before updating the pin. No upstream code was executed by this monitor."
  echo "::warning::$MESSAGE"
fi

{
  echo '## Official ReVanced upstream drift'
  echo
  echo "- Current ReForge stable pin: `$PINNED`"
  echo "- GitLab `main`: `$CURRENT`"
  echo "- Latest commit date: `$COMMIT_DATE`"
  echo "- $MESSAGE"
} >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
