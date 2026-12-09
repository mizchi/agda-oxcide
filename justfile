dev := if env("AGX_DEV_SHELL", "") == "1" { "" } else { "nix develop --command" }
run := dev + " opam exec --switch=. --"

default:
    @just --list

# Initialize fixtures and retain the pinned development environment.
setup:
    git submodule update --init --recursive
    mkdir -p .tools
    nix develop --profile .tools/dev-profile --command just _setup-switch toolchain

[private]
_setup-switch:
    sh tools/setup_switch.sh

# Print the tools resolved by the development environment.
toolchain:
    @{{ run }} sh -ec 'opam list --switch=. --installed --columns=name,version oxcaml-compiler dune ocamlformat; agda --version; just --version'

# Compile all targets with development warnings enabled.
build:
    {{ run }} dune build --profile dev @all

# Run the native tests and the verifier smoke tests.
test:
    {{ run }} tools/check.sh native

# Format OCaml sources and Dune files.
fmt:
    {{ run }} dune fmt

# Check formatting without modifying sources.
fmt-check:
    {{ run }} dune build @fmt

# Run the formatting check and the project verifier, including the full build.
check: fmt-check
    {{ run }} tools/check.sh all

# Run compatibility smoke tests against upstream Agda.
oracle:
    {{ run }} tools/check.sh oracle

# Produce CSV samples for all workloads or one named workload.
[positional-arguments]
bench *args:
    @{{ run }} dune exec --profile release tools/performance.exe -- bench "$@"

# Produce CSV samples from the Agda checking stages and workspace queries.
[positional-arguments]
bench-agda *args:
    @{{ run }} dune exec --profile release tools/performance.exe -- bench-agda "$@"

# Record raw benchmark samples, fixture hashes, and a summary.
[positional-arguments]
benchmark output=".tools/benchmarks":
    @{{ run }} dune build --profile release apps/agx/agx.exe tools/performance.exe
    @node tools/benchmark.mjs _build/default/apps/agx/agx.exe _build/default/tools/performance.exe "$1"

# Report sampled heap allocation sites for a named workload.
[positional-arguments]
profile *args:
    @{{ run }} dune exec --profile release tools/performance.exe -- profile "$@"
