# 0001: establish the implementation and evidence boundaries

Date: 2026-12-09

## Decisions

- Use `agx` as the CLI name and OxCaml as the implementation language. The owner
  changed the original name from `agox` to `agx` before implementation began.
- Work directly on `main` with small Conventional Commits. Write everything in
  English and retain decisions in this directory.
- Share immutable source snapshots, lossless red/green syntax, and checked HIR
  across tools. Build Cranelift IR programmatically; no Haskell output or textual
  IR serialization in the compilation path. The owner explicitly permits
  Cranelift's IR and prefers programmable invocation.
- A small Rust C ABI bridge is permitted for Cranelift, whose supported APIs are
  Rust APIs. The language front end and checker remain OxCaml.
- Keep safe Agda proofs beside their implementation. Explicitly distinguish
  mathematical model proofs from implementation refinement and foreign-code trust.
- Developer tooling can use a pinned Nix environment. End users receive native
  executables and must not need opam or the development environment.
- Start with correctness and performance-conscious storage; optimize using
  measured evidence. No speedup claim is justified yet.

## Evidence

The checkout had no commits or tracked files. No OxCaml, Dune, opam, or Agda was
on PATH; Nix and Rust were available. Upstream OxCaml supplies a Nix flake and
supports this machine's aarch64 macOS target. Pin its source revision rather than
following a moving branch. Upstream Agda provides native release binaries.

## Open work

The architecture is an implementation contract, not completed functionality.
Package compatibility, a sound dependent type checker, HIR lowering, runtime ownership,
incrementality, and standalone releases require separate evidence.
