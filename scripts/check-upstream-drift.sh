#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PINNED="$(python3 - "$ROOT/UPSTREAM_PINS.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["revanced_patches"]["commit"])
PY
)"
PINNED_VERSION="$(python3 - "$ROOT/UPSTREAM_PINS.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["revanced_patches"]["version"])
PY
)"
API="https://gitlab.com/api/v4/projects/80488462/repository/branches/main"
RESPONSE="$(curl --fail --location --silent --show-error "$API")"
CURRENT="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["commit"]["id"])' <<< "$RESPONSE")"
COMMIT_DATE="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["commit"]["committed_date"])' <<< "$RESPONSE")"
STABLE_API="https://api.revanced.app/v5/patches/version"
STABLE_RESPONSE="$(curl --fail --location --silent --show-error "$STABLE_API")"
STABLE_VERSION="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["version"].removeprefix("v"))' <<< "$STABLE_RESPONSE")"

if [[ "$STABLE_VERSION" == "$PINNED_VERSION" ]]; then
  VERSION_MESSAGE="Official ReVanced Patches API stable version matches the source pin ($PINNED_VERSION)."
  echo "::notice::$VERSION_MESSAGE"
else
  VERSION_MESSAGE="Official ReVanced Patches API stable version is $STABLE_VERSION, while ReForge's source pin is $PINNED_VERSION. Review source correspondence, full catalog, compatibility, signing, provenance, and legal status before changing pins."
  echo "::warning::$VERSION_MESSAGE"
fi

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
  echo "- ReForge source version: `$PINNED_VERSION`"
  echo "- Official Patches API stable version: `$STABLE_VERSION`"
  echo "- GitLab `main`: `$CURRENT`"
  echo "- Latest commit date: `$COMMIT_DATE`"
  echo "- $MESSAGE"
  echo "- $VERSION_MESSAGE"
} >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"

