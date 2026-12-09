# 0011: require zero third-party OxCaml dependencies

Date: 2026-12-09

The owner requires the OxCaml portion to have zero dependencies. Use only the
compiler's bundled standard library and runtime; do not introduce external
OCaml/opam libraries. Own the source, syntax, interning, building, allocation,
querying, and scanning primitives in this repository and retain their proofs and
tests alongside the code.

The current `agx_core` library has no external library stanza. The development
verifier uses bundled `Unix`; test executables depend on the local core library.
Cranelift remains a separately inventoried Rust backend, as explicitly requested.
Developer tools and the compiler's own build dependencies do not become agx
runtime dependencies. The developer verifier currently invokes Git, Agda, Dune,
jq, and sha256sum; that distinction is explicit rather than a claim that those
development commands have no dependencies.

The verifier inspects `dune describe external-lib-deps` and rejects libraries
outside the bundled `unix` allowlist. Tests inject allowed, forbidden, and malformed
reports through a temporary Dune executable to check that the gate fails closed.
