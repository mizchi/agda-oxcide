dev := if env("AGX_DEV_SHELL", "") == "1" { "" } else { "nix develop --command" }
run := dev + " opam exec --switch=. --"
oxcaml := "oxcaml-compiler.5.4.0-ox9"
dune := "dune.3.22.2+ox"
ocamlformat := "ocamlformat.0.29.0+ox"

default:
    @just --list

# Initialize fixtures and retain the pinned development environment.
setup:
    git submodule update --init --recursive
    mkdir -p .tools
    nix develop --profile .tools/dev-profile --command just _setup-switch toolchain

[private]
_setup-switch:
    #!/bin/sh
    set -eu
    if ! opam switch list --short >/dev/null 2>&1; then
        opam init --bare --no-setup --yes
    fi
    if [ ! -f _opam/.opam-switch/switch-config ]; then
        opam switch create . --yes --no-switch --assume-depexts --packages={{ oxcaml }} \
            --repos=ox=git+https://github.com/oxcaml/opam-repository.git,default
    fi
    opam install --switch=. --yes --assume-depexts {{ oxcaml }} {{ dune }} {{ ocamlformat }}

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

# Report sampled heap allocation sites for a named workload.
[positional-arguments]
profile *args:
    @{{ run }} dune exec --profile release tools/performance.exe -- profile "$@"
