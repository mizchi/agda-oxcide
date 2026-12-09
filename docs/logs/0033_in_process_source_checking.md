# 0033: check source through shared syntax and semantics

Date: 2026-12-09

Resolve source-owned names through canonical symbols and direct global slots.
Use checked expected-type cursors to elaborate explicit parameters and omitted
implicit lambdas. Do not duplicate the type checker normalizer in elaboration. Publish
a global name only after the type checker checks the complete definition. Unknown or
recursive references, duplicate declarations, invalid types, and goals fail.

Compose these stages in `services/check`. Return checked syntax/semantics on
success and byte-origin diagnostics on failure. Resource refusal remains distinct
from a type error. The owned `identity.agda` fixture now checks both explicit and
implicit dependent identity through our implementation without an Agda process.
Expose only owned fixture files to Dune; do not recursively scan upstream Git
corpora as build inputs. Add these fixtures explicitly to the service test.

This is an implemented dependent-function slice, not Phase 1 completion. Imports,
data, records, metas, full implicit application inference, complete layout,
mixfix, cubical features, proof search, formatting, and native compilation still
need implementation. Mathematical examples/outcome models remain distinct from
executable refinement. Upstream Agda stays an independent compatibility oracle.
