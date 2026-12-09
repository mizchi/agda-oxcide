# agx

An OxCaml implementation of an integrated Agda toolchain, designed around shared
in-memory infrastructure, explicit resource ownership, and independently checked
Agda specifications beside the code.

## Motivation

Agda makes expressive programs and machine-checked mathematics possible, but long
checking and build cycles can interrupt the act of thinking. We want editing a
dependently typed program to feel immediate: check the part that changed, reuse
what is still valid, and keep memory use predictable.

agx aims to combine a compiler, type checker, formatter, linter, and developer
workflows behind one coherent CLI. They should share a continuous path from
lossless surface syntax to resolved and checked semantics, rather than maintain
disconnected representations that lose comments, source origins, or meaning.
Programmable tree queries should make new tooling straightforward to build.

OxCaml offers explicit tools for controlling allocation, data layout, and safe
concurrency. A direct, in-memory Cranelift backend can remove generated Haskell
and an additional compiler invocation from the native compilation path. Neither
choice by itself solves the cost of dependent checking; conversion, sharing,
constraint solving, and incremental invalidation need their own careful design
and measurements.

The ambition is an exceptionally fast, readable, and beautiful language
implementation, with colocated Agda proofs and tests making its assumptions
visible. Speed must preserve the language's guarantees. Compatibility with real
Agda packages comes first, checking our own specifications follows, and measured
optimization continues from that foundation. End users should install agx and
work, without managing opam or a compiler-development environment.

Predictable resource use is part of performance. The current interner bounds
spelling storage and collision chains; incremental queries bound visits and
dependency depth. These limits refuse work explicitly and preserve completed
results. Semantic requests share reduction and proof-search budgets. Preemptive
cancellation and a total process-memory limit remain future work.

This repository is at the beginning of Phase 1. `agx check` implements an initial
dependent-function subset, including the owned explicit/implicit identity fixture.
It is **not yet a full Agda compiler**.
Package compatibility, self-hosting, and performance superiority have not been
established. See [the roadmap](docs/roadmap.md) for acceptance criteria and
[the decision log](docs/logs/0001_foundations.md) for the initial design.

## Development

On Apple Silicon macOS or x86-64 and ARM64 Linux, install Git, Nix with flakes
enabled, and `just`, then run the following from the checkout.

```sh
just setup
just check
just oracle
```

`just setup` checks out the pinned fixture submodules and installs OxCaml
`5.4.0-ox9`, Dune `3.22.2+ox`, and the OxCaml fork of OCamlFormat `0.29.0+ox`
into the local `_opam/` switch. The first run builds OxCaml from source. Nix
supplies Agda 2.8.0, opam, and the system tools for the build and verification.
The setup retains the Nix environment in `.tools/dev-profile`. If `just` is absent
from your shell, start with `nix develop --command just setup`.

`just check` runs the development build, formatting check, and the OxCaml
verifier under `tools/` for native and allocation tests, safe specifications,
fixture provenance, filename checks, and the dependency policy. `just oracle`
exercises the upstream Agda compatibility smoke baseline. CI uses the same
recipes, and command logs are available under `.tools/check_logs/`.

Use `just build` and `just test` for native iteration, and `just fmt` to apply
formatting. For a targeted build, enter `nix develop` and run
`opam exec --switch=. -- dune build lib/allocator/allocator_test.exe`. Dune reuses
incremental outputs in `_build/`.
`just toolchain` shows the resolved tools. All of these are development tools.
Distributed `agx` executables must not require opam, Dune, Nix, Rust, or Agda.

After `just build`, try the native entrypoint directly:

```sh
_build/default/apps/agx/agx.exe check tests/_fixtures/owned/identity.agda
```

Use `-` for standard input. Source byte limits, shared type-checking work budgets, and
distinct error exit statuses are documented in [the CLI](apps/agx/README.md).
Unsupported declarations and unresolved goals fail explicitly.

Use `just bench` to collect benchmark samples and `just profile` to investigate
heap allocations. See [allocation and timing measurements](docs/performance.md).

`nix build .#oxcaml` builds the pinned upstream compiler revision for qualification.
`nix build .#oxcaml_checked` also runs that revision's full upstream suite.

All source and project documentation is written in English.

## Workspace

Shared infrastructure lives in [`lib/`](lib/README.md) as separate Dune packages.
[`syntax/`](syntax/README.md) owns lossless language syntax; `semantics/` owns
resolution, elaboration, the type checker, and semantic queries as implemented.
Checking, proof assistance, formatting, linting, language-server features, and
native compilation share those layers. Native lowering consumes checked semantics.
Each library keeps its implementation, interface, Agda specification, and unit
tests together. [`tests/`](tests/_fixtures/README.md) contains cross-library tests
and the pinned compatibility corpus; `tools/` contains developer orchestration.
The root `dune-workspace` connects the packages and their declared dependencies.

## License

Original agx code is [MIT licensed](LICENSE). External fixtures and dependencies
retain their own licenses, including file-level exceptions. See
[licensing and provenance](docs/licensing.md).
