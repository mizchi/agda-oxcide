# Lossless syntax and queries

`tree.ml` provides position-independent green nodes, bounded per-owner hash
consing, lazy parented red views, cached child offsets, streaming reconstruction,
and programmable structural queries. Hash collisions are resolved by exact byte
or child-identity equality. Public arrays are copied before publication. A store
belongs to one domain; sharing the mutable store concurrently is not supported.

Queries traverse in preorder with O(depth) traversal state and support early
termination. Byte lookup uses binary search over cached child starts. Neither
traversal nor reconstruction recurses on the native stack. Query predicates can
request token text, which allocates a string only on that explicit request.

`tree.agda` proves width/reconstruction agreement, sibling offsets, preservation
under empty recovery nodes, and predicate evidence for successful model searches.
Its binary concatenation model corresponds to array-child concatenation, but is
not a verified implementation of hash consing, binary search, or the traversal
cursor. Tests cover these representation choices, repeated green nodes at
different red positions, ownership, bounded retention, and 20,000 levels of
nesting. A machine-checked OxCaml refinement remains open.

This is tree infrastructure, not an Agda parser. A syntax tree can be constructed
programmatically; grammatical surface views and semantic queries are subsequent
layers, not implied by these structural queries.
