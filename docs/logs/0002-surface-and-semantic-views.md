# 0002: make syntax and semantics a continuous shared infrastructure

Date: 2026-12-09

## Decision

The owner requires type checking, linting, and formatting to share infrastructure
without losing surface information or forcing semantic tools to work with an
uninterpreted CST. Keep a lossless green/red representation as the storage layer,
provide typed surface views over it, and layer resolved/elaborated/checked semantic
queries over syntax identities. Preserve explicit many-to-many origin maps from
HIR back to surface syntax. Do not introduce a disconnected, copied AST per tool.

## Rationale

Comments, spelling, layout, and invalid syntax matter to source tools. Scope,
universe constraints, expected types, and solver state matter to semantic tools.
Embedding the latter inside interned syntax breaks structural reuse and makes
identical text in different scopes unsoundly interchangeable. Queries allow tools
to ask for exactly the semantic precision they require.

Agda layout makes a blanket "trivia edits never affect checking" rule unsound.
Only a validated layout-aware surface result can justify skipping semantic work.

## Validation required

Tests must cover incomplete input, duplicate text in distinct scopes, trivia-only
edits that preserve layout, whitespace edits that change layout, synthetic HIR
origins, stale diagnostics, and cache invalidation after solver-policy changes.
These requirements are not marked implemented by writing this decision.
