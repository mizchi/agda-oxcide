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
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT HUP INT TERM
cat > "$scratch/dune" <<'MOCK'
#!/bin/sh
echo '(default ((external_deps ((unix required) (third_party required)))))'
MOCK
chmod +x "$scratch/dune"
if PATH="$scratch:$PATH" "$checker" dependencies > /dev/null 2>&1; then
  echo "third-party OCaml dependency unexpectedly accepted" >&2
  exit 1
fi
cat > "$scratch/dune" <<'MOCK'
#!/bin/sh
echo '; bundled and declared workspace libraries are allowed'
echo '(default ((external_deps ((unix required) (runtime_events required) (agx-source required) (agx-syntax.lexer required)))))'
MOCK
PATH="$scratch:$PATH" "$checker" dependencies > /dev/null
cat > "$scratch/agda" <<'MOCK'
#!/bin/sh
printf '%s\n' "$@"
MOCK
chmod +x "$scratch/agda"
discovered=$("$checker" proofs --agda "$scratch/agda")
case "$discovered" in
  *syntax/lexer/lexer.agda*) ;;
  *) echo "syntax implementation disappeared from proof discovery" >&2; exit 1 ;;
esac
cat > "$scratch/dune" <<'MOCK'
#!/bin/sh
echo '(default (external_deps ('
MOCK
if PATH="$scratch:$PATH" "$checker" dependencies > /dev/null 2>&1; then
  echo "malformed dependency report unexpectedly accepted" >&2
  exit 1
fi
echo "tools: CLI errors, infrastructure failures, and dependency policy passed"
