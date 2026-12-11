#!/usr/bin/env bash
# Posts one commit status to the private source repo for the commit under test.
# Usage: post-status.sh <context> <result> <description>
#   <result> is a GitHub Actions job result (success | failure |
#   cancelled | skipped) or "pending". Anything that is not "success" or
#   "pending" is posted as failure/error, so a missing or skipped run can
#   never look green by accident.
#   <description> is passed in by the caller (it carries the caller's run
#   id, e.g. "failure; run 12345678/1", so the source side can match a
#   status to its own dispatch). No target_url is ever posted: the source
#   commit must not link back to this public repo's runs.
# Needs: GH_TOKEN (GitHub App installation token, statuses: write on the
#        source repo ONLY),
#        SOURCE_REPO (owner/name of the private source repo),
#        SOURCE_SHA (the commit in the source repo being reported on).
set -euo pipefail

CONTEXT="${1:?context required}"
RESULT="${2:?result required}"
DESC="${3:?description required}"

case "$RESULT" in
  success) STATE="success" ;;
  pending) STATE="pending" ;;
  failure) STATE="failure" ;;
  *)       STATE="error" ;;
esac

curl --fail -sS -X POST \
  -H "Authorization: Bearer ${GH_TOKEN}" \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${SOURCE_REPO}/statuses/${SOURCE_SHA}" \
  -d "{\"state\":\"${STATE}\",\"context\":\"${CONTEXT}\",\"description\":\"${DESC}\"}"

echo "Posted ${CONTEXT} = ${STATE} to the source repo @ ${SOURCE_SHA}"
