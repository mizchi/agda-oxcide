# 0006: implement immutable source storage and queryable lossless trees

Date: 2026-12-09

## Implementation

Source snapshots retain arbitrary bytes. Checked half-open edits validate bounds
before arithmetic, copy into exclusively owned storage, and preserve old snapshots.
No-op edits reuse snapshot identity. Flat storage has O(file size) edit cost;
chunked snapshots remain a future improvement, not an existing performance claim.

Green tokens borrow source ranges, and immutable green parents own child arrays.
Per-store bounded hash consing validates exact equality after hashing. Red views
supply parent chains and absolute offsets. Cached child starts support binary
search for byte ownership. Preorder structural queries compose predicates, stop
early, and use O(depth) traversal scratch rather than recursive call-stack frames.
Semantic queries and an Agda parser are not implemented by this change.

## Evidence and limitations

The source suite checks 1,470 edits against a sequence reference, including invalid
ranges, embedded NUL, malformed UTF-8, Unicode, CRLF, and overflow-sized indices.
Tree tests cover reconstruction, array ownership, position-independent sharing,
multiple red occurrences, query composition, empty recovery nodes, cache bounds,
cross-store rejection, and 20,000 levels of nesting.

Colocated safe Agda specifications prove sequence reconstruction/edit laws and
tree width/offset/search-predicate laws. Both check with upstream Agda 2.8.0 and
2.9.0. These are model proofs plus implementation conformance tests; binary search,
hash consing, allocation, and the OxCaml runtime are not mechanically refined.

Initial executable tests passed with the available upstream OCaml bootstrap while
the pinned OxCaml compiler was building. The normal native check deliberately
rejects non-OxCaml compilers. Final OxCaml and CI results must be recorded separately.

## Continuous integration

Run naming/provenance checks independently of compiler setup. The verification
job uses the pinned development environment, safe proof checking, native tests,
and an explicitly labeled upstream oracle smoke baseline. A green oracle smoke
job is not agx package compatibility or proof of full-corpus acceptance.
