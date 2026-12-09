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

This repository is at the beginning of Phase 1. It is **not yet an Agda compiler**.
Package compatibility, self-hosting, and performance superiority have not been
established. See [the roadmap](docs/roadmap.md) for acceptance criteria and
[the decision log](docs/logs/0001_foundations.md) for the initial design.

## Development

`nix develop --profile .tools/dev_profile` supplies a pinned OxCaml compiler, Dune, Agda, and verification utilities without
modifying the user's global toolchain. These are developer dependencies;
distributed `agx` executables must not require opam, Dune, Nix, Rust, or Agda.

Run `tools/check.sh all` inside that environment for module tests,
safe specifications, fixture provenance, and filename checks. Run
`tools/check.sh oracle` for the upstream compatibility smoke baseline.
Development checks are implemented in OxCaml under `tools/`; Python is not required.

`nix build .#oxcaml_checked` additionally builds and runs the external compiler's
full upstream suite. Normal development builds the same pinned compiler source
and configuration, then runs agx's own native tests, proof checks, and allocation
checks; it does not rerun the external compiler's full suite on every source edit.

All source and project documentation is written in English.

## Workspace

Shared infrastructure lives in [`lib/`](lib/README.md) as separate Dune packages.
Each library keeps its implementation, interface, Agda specification, and unit
tests together. [`tests/`](tests/_fixtures/README.md) contains cross-library tests
and the pinned compatibility corpus; `tools/` contains developer orchestration.
The root `dune-workspace` connects the packages and their declared dependencies.

## License

Original agx code is [MIT licensed](LICENSE). External fixtures and dependencies
retain their own licenses, including file-level exceptions. See
[licensing and provenance](docs/licensing.md).
