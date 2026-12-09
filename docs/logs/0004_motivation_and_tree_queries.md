# 0004: explain the motivation and expose structural queries

Date: 2026-12-09

The owner requested a motivation section in the README and a query interface over
the internal tree. Document the editing-latency goal, shared surface/semantic
infrastructure, direct native backend, proof/readability goals, and standalone
user experience. Do not claim measured superiority before collecting evidence.

Provide programmable structural queries over the shared syntax representation.
Start with kinds, ranges, ancestors, descendants, and token predicates; semantic
queries can join these views once resolution and checking are implemented. Query
execution should not require dumping, parsing, or copying a second AST. The first
implementation must distinguish structural queries from future semantic queries.
