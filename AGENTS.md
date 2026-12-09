# Working agreements

- Write source, documentation, diagnostics, tests, and commit messages in English.
- Work directly on `main` with small commits and frequent pushes until the
  project owner changes this policy. Existing contributor pull requests can be
  reviewed and merged without changing that delivery policy.
- Make small commits using Conventional Commits. Never prefix titles with `[codex]`.
- Record decisions, rationale, evidence, and open questions in `docs/logs/`.
- Use lowercase `snake_case` for authored filenames, except standard names such
  as `README.md`, `AGENTS.md`, and tool-required names. Align module basenames:
  `source.ml`, `source.mli`, `source.agda`, and `source_test.ml`.
- Name components by their concrete responsibility, such as `semantics/typing`.
- Keep Agda specifications and proofs beside the implementation they describe.
  Do not create a root-level proof directory.
- Keep language-independent libraries under `lib/`. Put lexing, parsing, and
  lossless surface views under `syntax/`; put resolution, elaboration, the
  type checker, and semantic queries under `semantics/`. Services for checking,
  proving, formatting, linting, and language-server features share these layers.
  Product entrypoints belong in `apps/`; `tools/` is developer orchestration only.
  Colocate unit tests with implementations; reserve `tests/` for integration and fixtures.
- Express tests as named behavioral cases with clear expected and actual values.
  Prefer small functions over long monolithic test blocks. Preserve exhaustive
  boundary coverage when improving readability.
- Treat performance as a design constraint. Measure before claiming an improvement.
- Own performance-critical data structures and algorithms in this repository.
  Bound externally driven work, retained memory, collision chains, recursion,
  queues, and output. Treat resource exhaustion and cancellation as distinct from
  semantic errors; never cache an incomplete check as successful.
- Keep OxCaml code free of third-party OCaml/opam dependencies. The bundled
  standard library and runtime are allowed. Keep the Rust Cranelift bridge and
  developer-only executables distinct from the production runtime dependency graph.
- Preserve all source bytes, including trivia and malformed input, in syntax storage.
- Never accept unsupported syntax, unchecked declarations, or unresolved goals as success.
- Distinguish specification proofs, executable conformance tests, and end-to-end
  implementation refinement. Do not describe one as another.
- Run the checks relevant to each change. If a PR is created, verify its CI result.
- Prefix shell commands with `rtk`; use `rtk proxy` for unsupported commands.

See `/Users/nishimura/.codex/RTK.md` for the local shell convention.
