# 0030: check dependent functions with one shared type checker

Date: 2026-12-09

Implement a bidirectional type checker for predicative dependent Pi types,
explicit and implicit lambdas/applications, stratified universes, de Bruijn locals,
and checked acyclic globals. Check and prove must share this trust boundary: generated proof
candidates gain no special acceptance path.

Use semantic values, closures, and environments for beta/eta conversion. Global
references access previously checked values directly; no textual normalization
round trip exists. Validate type formation and the body before publishing a
global. Do not admit self/forward references before termination checking exists.
Universes are noncumulative, with no type-in-type policy or unchecked postulates.

Charge checking, evaluation, conversion, and quotation against shared request
fuel and depth. Failed or exhausted definitions never publish. Tests cover
dependent substitution, explicit/implicit distinction, universe separation,
conversion through a defined type-level function, normalization, invalid scope,
publication atomicity, and resource refusal.

The colocated safe Agda examples establish dependent identity/beta behavior and
the distinction between a natural level and its successor. They are not a
soundness or refinement proof of the executable type checker. Full Agda
compatibility, metas, inductive types, records, level polymorphism, cubical
features, and native lowering remain unfinished. The surface service must reject those features until
their corresponding checks exist.
