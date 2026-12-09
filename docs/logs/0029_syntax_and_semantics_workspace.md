# 0029: organize shared language infrastructure by responsibility

Date: 2026-12-09

The owner approved `syntax/` and `semantics/` as the shared language layers.
Lexing is language-specific syntax infrastructure, so move it out of `lib/` and
expose it as `agx-syntax.lexer` inside the syntax package. Keep language-independent
UTF-8, allocation, interning, storage, and query primitives in `lib/`.

Syntax owns lexing, parsing, layout, and lossless surface views. Semantics owns
resolution, elaboration, the checking kernel, checked terms, and semantic queries.
Checking, proving, formatting, linting, language-server features, and native
compilation share these layers. User workflows belong in `services/`, product
entrypoints in `apps/`, native backends in `backends/`, and developer orchestration
in `tools/`. Create these packages with their implementations, not as placeholders.

Extend proof, test-colocation, filename, and dependency-policy discovery to all
implementation roots. Moving a component must never remove it from verification.
The dependency gate continues to permit exact declared owned library names only,
alongside explicitly permitted bundled runtime libraries.
