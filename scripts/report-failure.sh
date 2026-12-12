#!/usr/bin/env bash
# Files the failing-test details as an issue in the PRIVATE source repo,
# so nothing about the failure is printed in this public repo's logs.
# Usage: report-failure.sh <suite> <shard> <logfile>
# Needs: GH_TOKEN (GitHub App installation token, issues: write on the
#        source repo ONLY),
#        SOURCE_REPO (owner/name of the private source repo),
#        TEST_SHA (the commit that was tested).
# Called by the report job in run.yml. The shard jobs hold no write
# token, so the file passed in is the report job's own per-suite result
# summary, not raw test output (raw output never leaves the runner).
# Optional env: SUITE_KIND (infrastructure | test-failure) and
# FAILURE_CATEGORY (one category word, e.g. dependency-resolution),
# as classified by the report job — when set, both are stated in the
# issue body. Still no test names and no log excerpts, ever.
set -uo pipefail

SUITE="${1:?suite required}"
SHARD="${2:?shard required}"
LOG="${3:?log file required}"
KIND="${SUITE_KIND:-}"
CATEGORY="${FAILURE_CATEGORY:-}"

# Pull out only the failure-relevant lines: failing test headers,
# assertion errors and stack tops. Capped so the issue stays readable.
DETAILS="$(grep -E "FAILURE|AssertionError|expected|Tests run:.*(Failures: [1-9]|Errors: [1-9])|●.*›|✕" "$LOG" | head -60 || true)"
if [ -z "$DETAILS" ]; then
  # No classic failure lines (e.g. the caller passed a short result
  # summary instead of raw test output): file the file's own content.
  DETAILS="$(head -60 "$LOG" || true)"
fi
if [ -z "$DETAILS" ]; then
  DETAILS="(no details available — the run may have failed before tests started; check the private repo's own CI for this commit)"
fi

SHORT_SHA="$(printf '%s' "${TEST_SHA:-unknown}" | cut -c1-8)"
TITLE="[org-builder] ${SUITE} shard ${SHARD} failed @ ${SHORT_SHA}"

python3 - "$TITLE" "$DETAILS" "$KIND" "$CATEGORY" <<'PY' > "$RUNNER_TEMP/issue.json"
import json, sys
title, details, kind, category = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
body = (
    "Filed automatically by the org builder so the failure details stay "
    "in this private repo instead of the public builder's logs.\n\n"
)
if kind:
    body += f"kind: {kind}\n"
if category and category != "-":
    body += f"failure category: {category}\n"
if kind or (category and category != "-"):
    body += "\n"
body += f"```\n{details[:5000]}\n```"
print(json.dumps({"title": title, "body": body}))
PY

curl -sS -X POST \
  -H "Authorization: Bearer ${GH_TOKEN}" \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${SOURCE_REPO}/issues" \
  -d @"$RUNNER_TEMP/issue.json" > /dev/null

echo "Failure details filed privately in the source repo."
