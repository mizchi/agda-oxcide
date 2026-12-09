# 0024: bound interning work and retained spelling storage

Date: 2026-12-09

The owner requires repository-owned performance primitives, permits OxCaml's
bundled standard library and Cranelift, and explicitly requires denial-of-service
resistance. Fast noncryptographic hashes are lookup accelerators; their speed or
random seed is not a collision-resistance argument. Exact equality remains
mandatory. Cryptographic provenance digests retain their separate purpose.

The existing interner bounded only entry count. Its spelling chains had no cap,
and its hash mixed bytes with a commutative XOR expression. Replace its generic
hash table with an owned, power-of-two bucket array and bounded chains. Mix bytes
in order, cache full hashes on symbols, and cap the actual bucket chain, including
entries whose different full hashes share a bucket. This implementation does not
claim FxHash compatibility or a measured throughput improvement. A shared owned
hash primitive remains planned.

Retain the existing `create ~capacity` entry point with explicit conservative
defaults: 64 MiB retained spelling bytes, 1 MiB per spelling, and 64 entries per
chain. Add a constructor for workload-specific limits and expose retained-byte
accounting. Quotas are nonnegative, subtraction guards avoid integer overflow,
and spelling length is checked before hashing. Misses check byte and chain
quotas before copying. Hits remain valid at entry/byte capacity. Resource refusals
preserve counters and published symbol identities. An empty spelling costs one
entry even though it retains zero spelling bytes.

Growth constructs a fresh table before publishing it, and doubling cannot
lengthen a chain. It can take linear time and temporarily retain both arrays.
The entry limit bounds metadata growth; spelling-byte accounting is not a total
heap or resident-memory limit. The existing repeated-hit allocation check must
continue to pass. Named boundary and collision tests are colocated with the
implementation. Safe Agda laws cover abstract quota monotonicity and refusal
preserving credit, in addition to canonical lookup. They do not refine runtime
array operations or prove whole-program resource safety.

Extend this policy through future parser, dependent conversion, unification,
normalization, tree queries, and workspace scheduling: explicit work/allocation/
depth/output budgets, cooperative cancellation at bounded intervals, bounded
queues, and request-scoped ownership. Limits must terminate with a distinct
resource diagnostic; they must not accept unchecked terms, become semantic type
errors, or poison cached successful results. Recoverability after cancellation
or exhaustion belongs in the conformance suite. Parallelism must remain bounded
by a shared request/workspace budget rather than multiplying per-worker limits.
The dependent type checker must account for reduction/unfolding steps, metavariables,
constraints, and search branches. Batch charges may amortize checks over known
bounded SIMD/SWAR or traversal chunks; each chunk must still have a finite work
bound and a cancellation checkpoint. Wall-clock deadlines alone do not provide
deterministic work accounting.

This commit protects the interner's specified dimensions. Existing tree storage
can retain arbitrarily large source snapshots, structural traversal has no work
budget, and incremental dependency validation is recursive and unbounded. No
Agda type checking, input sandbox, process memory limit, preemptive callback timeout,
or complete end-to-end DoS defense exists yet. Arbitrary developer callbacks
cannot be interrupted merely by placing cooperative checks around them. Track
and close these gaps as the corresponding implementations land.
