#!/usr/bin/env bash
# Runs one shard of the private project's backend test suite.
# Usage (from the backend/ directory): backend-shard.sh <shard-index> <shard-count>
#
# How the split works: every test class under src/test is listed, sorted,
# and numbered. This shard takes the classes where
# (line-number - 1) % shard-count == shard-index — the same hash-free,
# deterministic split as cksum(name) % N, but stable because the list is
# sorted first. Every class lands in exactly one shard, none run twice.
#
# First-run check: the class counts printed by all shards must add up to
# the full class count, and the test counts to the full suite count.
set -euo pipefail

SHARD="${1:?shard index required}"
TOTAL="${2:?shard count required}"

mapfile -t ALL < <(
  find src/test -type f \( -name '*Test.java' -o -name '*Tests.java' -o -name '*IT.java' \) \
    | sed -e 's#^src/test/java/##' -e 's#/#.#g' -e 's#\.java$##' \
    | sort
)

MINE=()
for i in "${!ALL[@]}"; do
  if (( i % TOTAL == SHARD )); then
    MINE+=("${ALL[$i]}")
  fi
done

echo "Shard ${SHARD}/${TOTAL}: ${#MINE[@]} of ${#ALL[@]} test classes"

if (( ${#MINE[@]} == 0 )); then
  echo "No classes in this shard — nothing to run."
  exit 0
fi

LIST="$(IFS=,; echo "${MINE[*]}")"
exec ./mvnw -B test -Dtest="$LIST" -DfailIfNoSpecifiedTests=false
