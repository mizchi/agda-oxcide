#!/bin/sh
set -eu

# Launch outside `dune exec`: the verifier builds the complete workspace itself.
cd "$(dirname "$0")/.."
dune build --build-dir _build tools/check.exe
exec ./_build/default/tools/check.exe "$@"
