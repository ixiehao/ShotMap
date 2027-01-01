#!/bin/bash
# Submit one or more signed DMGs to Apple Notarization, staple tickets and
# refresh checksums. Only run with an explicit Developer ID identity and
# notarytool keychain profile.
set -euo pipefail

: "${DEVELOPER_ID_APPLICATION:?Set the exact Developer ID Application identity.}"
: "${NOTARYTOOL_PROFILE:?Set the notarytool keychain profile name.}"
if [[ $# -lt 1 ]]; then
  printf 'Usage: %s DMG [DMG ...]\n' "$0" >&2
  exit 2
fi
if ! security find-identity -v -p codesigning 2>/dev/null | /usr/bin/grep -Fq -- "\"${DEVELOPER_ID_APPLICATION}\""; then
  printf 'Developer ID identity unavailable: %s\n' "$DEVELOPER_ID_APPLICATION" >&2
  exit 2
fi
if ! xcrun notarytool history --keychain-profile "$NOTARYTOOL_PROFILE" --output-format json >/dev/null 2>&1; then
  printf 'notarytool profile unavailable or cannot authenticate: %s\n' "$NOTARYTOOL_PROFILE" >&2
  exit 2
fi

for dmg in "$@"; do
  [[ -f "$dmg" ]] || { printf 'Missing DMG: %s\n' "$dmg" >&2; exit 1; }
  dir="$(cd "$(dirname "$dmg")" && pwd)"
  base="$(basename "$dmg")"
  log="$dir/${base}.notarization.json"
  codesign --verify --strict --verbose=2 "$dmg"
  printf 'Submitting %s\n' "$dmg"
  xcrun notarytool submit "$dmg" --keychain-profile "$NOTARYTOOL_PROFILE" \
    --wait --output-format json > "$log"
  status="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["status"])' "$log")"
  submission="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["id"])' "$log")"
  printf 'Notarization %s: %s (%s)\n' "$status" "$submission" "$base"
  if [[ "$status" != Accepted ]]; then
    xcrun notarytool log "$submission" --keychain-profile "$NOTARYTOOL_PROFILE" \
      "$dir/${base}.notarization-log.json" || true
    exit 1
  fi
  xcrun stapler staple -v "$dmg"
  xcrun stapler validate -v "$dmg"
  codesign --verify --strict --verbose=2 "$dmg"
  spctl --assess --type open --context context:primary-signature -vv "$dmg"
  (cd "$dir" && shasum -a 256 "$base" > "$base.sha256")
  if [[ -f "$dir/build-info.json" ]]; then
    python3 - "$dir/build-info.json" "$log" "$DEVELOPER_ID_APPLICATION" <<'PYTHON'
import json
import os
import sys
import tempfile
from pathlib import Path

path, receipt_path = map(Path, sys.argv[1:3])
info = json.loads(path.read_text())
receipt = json.loads(receipt_path.read_text())
if info.get("signing") != "Developer ID Application" or info.get("signing_identity") != sys.argv[3]:
    raise SystemExit("Build provenance does not match the notarized signing identity")
if receipt.get("status") != "Accepted" or not receipt.get("id"):
    raise SystemExit("Accepted notarization receipt required")
info.update(notarized=True, notarization_submission_id=receipt["id"])
with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as output:
    json.dump(info, output, indent=2)
    output.write("\n")
    temporary_path = output.name
os.replace(temporary_path, path)
PYTHON
  fi
  printf 'Stapled and checksum refreshed: %s\n' "$dmg"
done
