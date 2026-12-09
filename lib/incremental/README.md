# Incremental query engine

Inputs and derived queries have typed values and explicit equality. Reads record
actual direct dependencies and their last semantic change revisions. After an
input edit, validation recursively refreshes dependencies. A recomputed but equal
result keeps its previous identity and change revision, preventing unnecessary
downstream recomputation. Conditional dependencies are replaced after each run.

Callbacks must be pure and read all inputs through the supplied reader. Use input
queries for target, compiler policy, transparency, and other settings. Readers
expire after evaluation; foreign engines, mutation during a query, hidden reads
through `get` (including a captured different engine), and dependency cycles are rejected.
A mode-safe thread-local evaluation guard isolates domains, threads, and preemptible
fibers without a global reentrancy flag. Exceptions do not publish
partial results. Equality callbacks must also be pure and stable.

This is a single-owner, in-memory engine. It does not yet provide cancellation,
concurrent scheduling, persistent caching, arbitrary callback purity enforcement, cache
eviction, or stack-safe validation of arbitrarily deep dependency graphs. It is
infrastructure for future incremental parsing/checking, not evidence that those
stages already exist.

Portable entrypoints allow each domain to create and use its own engine. Engines
and mutable query cells retain single-owner lifetimes.

`incremental.agda` proves value-preserving cache reuse and congruence of pure
consumers under result backdating, plus unchanged-dependency aggregation. It does
not prove the mutable stamp protocol or dependency capture implementation. Tests
compare edited results with fresh calculations and cover unrelated edits, equal
inputs/results, dynamic branches, reader lifetime, errors, cycles, and ownership.
