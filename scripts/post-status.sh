#!/usr/bin/env bash
# Posts one commit status to the private source repo for the commit under test.
# Usage: post-status.sh <context> <job-result> <target-url>
#   <job-result> is a GitHub Actions job result: success | failure |
#   cancelled | skipped. Anything that is not "success" is posted as a
#   failure, except "skipped", which is posted as success only when the
#   suite genuinely did not need to run — the caller decides; here a
#   skipped suite is posted as an error so a missing run can never look
#   green by accident.
# Needs: GH_TOKEN (fine-grained token, Statuses: write on the source repo ONLY),
#        SOURCE_REPO (owner/name of the private source repo),
#        SOURCE_SHA (the commit in the source repo being reported on).
set -euo pipefail

CONTEXT="${1:?context required}"
RESULT="${2:?job result required}"
TARGET_URL="${3:-}"

case "$RESULT" in
  success) STATE="success"; DESC="Passed in the org builder" ;;
  failure) STATE="failure"; DESC="Failed in the org builder" ;;
  *)       STATE="error";   DESC="Did not pass in the org builder ($RESULT)" ;;
esac

curl --fail -sS -X POST \
  -H "Authorization: Bearer ${GH_TOKEN}" \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${SOURCE_REPO}/statuses/${SOURCE_SHA}" \
  -d "{\"state\":\"${STATE}\",\"context\":\"${CONTEXT}\",\"description\":\"${DESC}\",\"target_url\":\"${TARGET_URL}\"}"

echo "Posted ${CONTEXT} = ${STATE} to the source repo @ ${SOURCE_SHA}"
