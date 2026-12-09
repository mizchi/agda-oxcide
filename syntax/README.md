# Shared syntax infrastructure

Own language-specific lexing, parsing, layout, and lossless surface views here.
Checking, proof assistance, formatting, linting, language-server features, and
native compilation consume this shared layer. Depend on language-independent
data structures under `lib/`; do not depend on a native backend.

| Component | Responsibility | Public library |
| --- | --- | --- |
| `lexer` | Lossless tokens, source positions, lexical diagnostics | `agx-syntax.lexer` |
| `surface` | Source-owned grammatical views for dependent functions | `agx-syntax.surface` |

Semantic infrastructure belongs in `semantics/`; user-facing workflows belong
in `services/`, product entrypoints in `apps/`, and developer orchestration in
`tools/`. Add packages when implemented, without empty service placeholders.
Keep implementations, interfaces, specifications, tests, and local documentation
together. Incomplete syntax remains useful to tools and never counts as a
successful type check.
