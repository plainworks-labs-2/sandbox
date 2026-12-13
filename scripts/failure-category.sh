#!/usr/bin/env bash
# Prints exactly one public line: "failure-category: X".
# Usage: failure-category.sh <backend|frontend> <logfile>
#
# Called by the shard Work steps in run.yml on a shard's FINAL failure.
# It scans the captured test log (which itself is never printed) for a
# few well-known failure signatures and prints ONLY the category word —
# never the matched line, never a test or class name — so the public
# log gains one diagnostic word and nothing else.
#
# Categories, in the order they are checked:
#   dependency-resolution  Maven could not resolve/download artifacts.
#   network-fetch          A fetch died before the build could start:
#                          a rate-limited, reset or timed-out download
#                          (the Maven distribution download prints
#                          wget/curl-style errors), a proxy tunnel
#                          failure, a failed archive unpack, or no
#                          space left on device while unpacking.
#                          Checked before database-connection so a
#                          download tool's "Connection refused" line is
#                          not mistaken for a database failure.
#   database-connection    Postgres/JDBC connection failures. (The
#                          "Connection refused" signature is matched
#                          plainly; in this log the only long-lived
#                          connection is the test datasource.)
#   compilation            The build failed before tests could run.
#   vm-crash               The test JVM (or the Maven JVM itself) died
#                          before producing a summary: forked-VM death,
#                          OOM, wrapper/JVM startup failure.
#   test-execution         A test summary exists but the run still
#                          exited non-zero: tests ran and failed.
#   unknown                None of the above matched.
set -uo pipefail

SUITE="${1:?suite required}"
LOG="${2:?log file required}"

category="unknown"
if grep -Eq "Could not resolve dependencies|Failed to read artifact descriptor|Non-resolvable|Could not transfer artifact" "$LOG" 2>/dev/null; then
  category="dependency-resolution"
elif grep -Eq "ERROR 429|Failed to fetch|Connection timed out|Connection reset|Failed to unzip|ZipException|No space left on device|Unable to tunnel through proxy|wget:|curl:" "$LOG" 2>/dev/null; then
  category="network-fetch"
elif grep -Eq "PSQLException|JDBCConnectionException|Connection refused|FATAL:" "$LOG" 2>/dev/null; then
  category="database-connection"
elif grep -Eq "COMPILATION ERROR|cannot find symbol|Compilation failure" "$LOG" 2>/dev/null; then
  category="compilation"
elif grep -Eq "terminated without properly saying goodbye|Could not find or load main class|Could not create the Java Virtual Machine|OutOfMemoryError|corrupted STDOUT|^Killed" "$LOG" 2>/dev/null; then
  category="vm-crash"
else
  case "$SUITE" in
    backend)  AGG='^\[(INFO|ERROR|WARNING)\] Tests run:|^Tests run:' ;;
    frontend) AGG='^Tests:' ;;
    *)        AGG='a^' ;;
  esac
  if grep -Eq "$AGG" "$LOG" 2>/dev/null; then
    category="test-execution"
  fi
fi

echo "failure-category: $category"
