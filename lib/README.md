# Workspace libraries

Each directory is an independently named Dune package with a public library,
implementation, interface, safe Agda model, and colocated unit tests. Dependencies
are declared explicitly in the local `dune` file. Packages install their
specifications beside implementation sources and retain the project's MIT notice.

| Library | Responsibility | Runtime workspace dependencies |
| --- | --- | --- |
| `allocator` | Owned byte storage and generation-checked allocations | None |
| `builder` | Reusable byte-string construction | None |
| `byte_scan` | Scalar and SWAR byte search | None |
| `incremental` | Typed dependency queries and result backdating | None |
| `interner` | Owner-scoped canonical spellings | `source` |
| `lexer` | Lossless token arrays, source positions, and lexical diagnostics | `source`, `tree`, `utf8` |
| `source` | Immutable source snapshots and byte ranges | None |
| `test_support` | Named cases and assertions for unit tests | None; test-only package |
| `tree` | Lossless green/red storage and structural queries | `source` |
| `utf8` | Allocation-free scalar decoding and bytewise error recovery | None |

All libraries use the bundled OxCaml standard library and runtime. There are no
third-party OCaml dependencies. The root `dune-workspace` connects the packages;
`dune build @all` and `dune runtest` cover the entire workspace. `tests/` holds
cross-library integration tests and compatibility fixtures, while `tools/` holds
developer orchestration. Agda-specific frontend/backend packages will be added
when implemented, rather than represented by empty placeholder libraries.
