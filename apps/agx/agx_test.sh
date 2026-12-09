#!/bin/sh
set -eu
agx=$1
identity=$2
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT HUP INT TERM

"$agx" --help | grep -q 'Usage: agx'
"$agx" --version | grep -q 'agx (development)'
"$agx" check "$identity" | grep -q '(2 definitions)'
PATH=/nonexistent "$agx" check "$identity" >"$scratch/standalone"
grep -q '(2 definitions)' "$scratch/standalone"
printf 'module M where' >"$scratch/exact.agda"
"$agx" check --max-bytes 14 "$scratch/exact.agda" >"$scratch/exact"

expect_exit() {
  expected=$1
  shift
  if "$agx" "$@" >"$scratch/output" 2>&1; then
    echo 'an invalid agx request succeeded' >&2
    exit 1
  else
    actual=$?
    test "$actual" -eq "$expected"
  fi
}

printf 'bad : Set\nbad = Set\n' >"$scratch/bad.agda"
expect_exit 1 check "$scratch/bad.agda"
grep -q 'typing: type mismatch' "$scratch/output"
printf 'goal : Set\ngoal = ?\n' >"$scratch/goal.agda"
expect_exit 1 check "$scratch/goal.agda"
grep -q 'unsolved goal' "$scratch/output"
printf '\377' >"$scratch/invalid.agda"
expect_exit 1 check "$scratch/invalid.agda"
grep -q 'lexical: invalid UTF-8' "$scratch/output"
expect_exit 2 check
expect_exit 2 unknown
expect_exit 2 check --max-steps -1 "$identity"
expect_exit 3 check --max-steps 0 "$identity"
expect_exit 3 check --max-bytes 1 "$identity"
printf ' ' >>"$scratch/exact.agda"
expect_exit 3 check --max-bytes 14 "$scratch/exact.agda"
expect_exit 4 check "$scratch/missing.agda"
printf '' | "$agx" check --max-bytes 0 - | grep -q '(0 definitions)'
printf 'U : Set₁\nU = Set\n' | "$agx" check - | grep -q '(1 definitions)'
printf 'U : Set₁  \nU = Set  ' >"$scratch/style.agda"
expect_exit 1 fmt --check "$scratch/style.agda"
expect_exit 1 lint "$scratch/style.agda"
grep -q 'trailing whitespace' "$scratch/output"
"$agx" fmt "$scratch/style.agda" >"$scratch/formatted.agda"
"$agx" fmt --check "$scratch/formatted.agda"
"$agx" lint "$scratch/formatted.agda"
"$agx" check "$scratch/formatted.agda" | grep -q '(1 definitions)'
expect_exit 1 fmt "$scratch/invalid.agda"
expect_exit 1 lint "$scratch/goal.agda"
grep -q 'visible unsolved goal' "$scratch/output"
echo 'agx: source checking, stdin, bounded input, diagnostics, and exit statuses passed'
printf 'id : (A : Set) → A → A\nid = ?\n' >"$scratch/proof.agda"
"$agx" prove "$scratch/proof.agda" >"$scratch/proof"
grep -q '^proof ' "$scratch/proof"
candidate=$(sed -n '2p' "$scratch/proof")
printf 'id : (A : Set) → A → A\nid = %s\n' "$candidate" >"$scratch/completed.agda"
"$agx" check "$scratch/completed.agda" | grep -q '(1 definitions)'
expect_exit 3 prove --max-search 0 "$scratch/proof.agda"
expect_exit 1 prove "$scratch/goal.agda"
echo 'agx: proof candidates check again through the ordinary source workflow'

frame() {
  message=$1
  length=$(printf '%s' "$message" | wc -c | tr -d ' ')
  printf 'Content-Length: %s\r\n\r\n%s' "$length" "$message"
}
{
  frame '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}'
  frame '{"jsonrpc":"2.0","id":2,"method":"shutdown"}'
  frame '{"jsonrpc":"2.0","method":"exit"}'
} >"$scratch/lsp_input"
PATH=/nonexistent "$agx" lsp <"$scratch/lsp_input" >"$scratch/lsp_output" 2>"$scratch/lsp_error"
test ! -s "$scratch/lsp_error"
grep -q '"positionEncoding":"utf-16"' "$scratch/lsp_output"
test "$(grep -o 'Content-Length:' "$scratch/lsp_output" | wc -l | tr -d ' ')" -eq 2
printf 'Content-Length: -1\r\n\r\n' >"$scratch/lsp_bad"
expect_exit 2 lsp <"$scratch/lsp_bad"
grep -q 'protocol: invalid Content-Length' "$scratch/output"
expect_exit 1 lsp </dev/null
echo 'agx: standalone language server framing and lifecycle passed'
