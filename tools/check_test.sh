#!/bin/sh
set -eu

checker=$1
"$checker" --help > /dev/null
if "$checker" unknown_action > /dev/null 2>&1; then
  echo "unknown check action unexpectedly succeeded" >&2
  exit 1
else
  code=$?
  test "$code" -eq 2
fi
if "$checker" proofs --agda /nonexistent/agx-test-agda > /dev/null 2>&1; then
  echo "missing oracle unexpectedly succeeded" >&2
  exit 1
else
  code=$?
  test "$code" -eq 1
fi
echo "tools: help, invalid action, and infrastructure failure passed"
