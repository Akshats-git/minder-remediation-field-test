#!/usr/bin/env bash
# Run every repository-level OpenSSF baseline rule against entity.yaml with
# mindev, one rule at a time, and record pass/fail plus any remediation
# preview or output.
#
# Usage: TEST_AUTH_TOKEN=... ./run-all.sh dry_run|on
set -euo pipefail

mode="${1:-dry_run}"
case "$mode" in dry_run|on) ;; *) echo "usage: $0 dry_run|on" >&2; exit 2 ;; esac
: "${TEST_AUTH_TOKEN:?set TEST_AUTH_TOKEN first}"

cd "$(dirname "$0")"
out="results/$(date +%Y%m%d-%H%M%S)-$mode"
mkdir -p "$out/profiles"
printf '%-16s %-14s %s\n' RULE REMEDIATION RESULT > "$out/summary.txt"

for rule in rules/*.yaml; do
  name="$(basename "$rule" .yaml)"

  # Only repository rules: release rules need a release entity.
  grep -q '^  in_entity: repository' "$rule" || continue

  # Which kind of remediation does the rule define, if any?
  rtype="$(awk '
    /^  remediate:/ {in_r=1; next}
    in_r && /^  [^ ]/ {in_r=0}
    in_r && /^    type:/ {print $2; exit}
  ' "$rule")"
  rtype="${rtype:-none}"

  # The pull_request dry run panics at info/debug level (mindersec/minder#7271),
  # while the REST dry run only prints its curl preview at debug level.
  level=debug
  [ "$rtype" = pull_request ] && level=warn

  profile="$out/profiles/$name.yaml"
  cat > "$profile" <<PROFILE
version: v1
type: profile
name: field-test-$name
context:
  provider: github
remediate: $mode
alert: "off"
repository:
  - type: $name
    def: {}
PROFILE

  log="$out/$name.log"
  set +e
  ./bin/mindev ruletype test -e entity.yaml -p "$profile" -r "$rule" \
    -d data-sources/baselineghapi.yaml -d data-sources/spdx.yaml \
    --log-level "$level" > "$log" 2>&1
  set -e

  if grep -q 'entity conforms' "$log"; then result=pass
  elif grep -qi 'evaluation skipped\|ErrEvaluationSkipped' "$log"; then result=skipped
  elif grep -qi 'evaluation failure\|evaluation failed\|does not conform' "$log"; then result=fail
  else result=error
  fi
  grep -q 'panic:' "$log" && result="$result+panic"

  # Keep the human-readable part: non-JSON lines plus any dry-run curl message.
  {
    grep -v '^{' "$log" || true
    grep '^{' "$log" | jq -r 'select(.message? // "" | test("curl|dry run|Dry run"; "i")) | .message' 2>/dev/null || true
  } > "$out/$name.preview.txt"

  printf '%-16s %-14s %s\n' "$name" "$rtype" "$result" | tee -a "$out/summary.txt"
done

echo "results in $out"
