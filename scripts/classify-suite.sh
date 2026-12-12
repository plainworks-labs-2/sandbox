#!/usr/bin/env bash
# Classifies one suite's outcome for the report job in run.yml.
# Usage: classify-suite.sh <backend|frontend> <job-result> <logdir>
#
# <logdir> holds the downloaded public job logs of the suite's shards
# from THIS run, one file per shard named "<shard>.log" (the report job
# fetches them from this repo's own Actions API). Those logs contain
# only the quiet public lines the shard steps printed: the aggregate
# summary line, the retry note, the failure-category line and the
# "finished with exit code" line. Raw test output is never in them,
# and nothing from them is printed here either.
#
# Prints exactly three lines:
#   STATE=success|failure|error
#   KIND=none|test-failure|infrastructure
#   CATEGORY=-|<category word>
#
# Rules: a successful suite stays success. Otherwise each shard's FINAL
# attempt — the part of its log after the last retry note — decides:
# a shard that finished non-zero WITH an aggregate summary produced a
# real test result; a shard that failed WITHOUT one (or whose log is
# missing entirely) died in infrastructure: checkout, setup, dependency
# download, the database service, a lost runner, ... Any infrastructure
# shard makes the suite an infrastructure failure (state "error");
# only shards with summaries make it a test "failure". The category is
# the first non-unknown failure-category an infrastructure shard
# printed, else "unknown".
set -uo pipefail

SUITE="${1:?suite required}"
RESULT="${2:?job result required}"
LOGDIR="${3:?log directory required}"

if [ "$RESULT" = "success" ]; then
  printf 'STATE=success\nKIND=none\nCATEGORY=-\n'
  exit 0
fi

case "$SUITE" in
  backend)  AGG='Tests run: [0-9]+, Failures: [0-9]+, Errors: [0-9]+, Skipped: [0-9]+' ;;
  frontend) AGG='Tests: +([0-9]+ (failed|passed)|0 total)' ;;
  *)        AGG='a^' ;;
esac

infra=0
testfail=0
category=""

shopt -s nullglob
logs=( "$LOGDIR"/*.log )
if [ "${#logs[@]}" -eq 0 ]; then
  # The suite failed but no shard log could be read: nothing proves
  # any test ran, so this cannot be called a test failure.
  infra=1
fi

SEG="$(mktemp)"
trap 'rm -f "$SEG"' EXIT
for f in "${logs[@]}"; do
  # Final attempt only: reset the buffer at every retry note, so what
  # remains is the segment after the last one.
  awk '/no test summary on first attempt, retrying once/ { buf=""; next } { buf = buf $0 "\n" } END { printf "%s", buf }' "$f" > "$SEG"
  code="$(grep -oE 'finished with exit code [0-9]+' "$SEG" | tail -1 | grep -oE '[0-9]+$')"
  if [ "$code" = "0" ]; then
    continue
  fi
  if grep -Eq "$AGG" "$SEG"; then
    testfail=1
  else
    infra=1
    shard_category="$(grep -oE 'failure-category: [a-z-]+' "$SEG" | tail -1 | sed 's/^failure-category: //')"
    if [ -n "$shard_category" ] && [ "$shard_category" != "unknown" ]; then
      category="$shard_category"
    elif [ -z "$category" ]; then
      category="$shard_category"
    fi
  fi
done

if [ "$infra" -ne 0 ]; then
  printf 'STATE=error\nKIND=infrastructure\nCATEGORY=%s\n' "${category:-unknown}"
elif [ "$testfail" -ne 0 ]; then
  printf 'STATE=failure\nKIND=test-failure\nCATEGORY=test-execution\n'
else
  # No shard log shows a failure, yet the job result was not success
  # (e.g. the suite was cancelled): never call that a test failure.
  printf 'STATE=error\nKIND=infrastructure\nCATEGORY=unknown\n'
fi
