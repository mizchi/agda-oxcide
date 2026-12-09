# 0012: add dependency queries and scalar/SWAR byte-search foundations

Date: 2026-12-09

## Incremental queries

Implement an in-memory, single-owner engine with typed inputs, captured direct
dependencies, revision validation, and result backdating. Recomputed but equal
results retain their old identity and semantic-change revision. Replace dynamic
dependencies after evaluation; unrelated inputs and obsolete branches must not
force recomputation. Reject mixed engines, expired readers, mutation during a
query, hidden reads through the top-level getter, and cycles. Exceptions must not
publish partial results. Callbacks and equality predicates have a documented
purity contract; there is no cross-engine purity checker.

Native tests passed for all these cases and 1,001 successive edits compared with
fresh arithmetic results. The safe Agda model proves value-preserving reuse,
consumer congruence under backdating, and unchanged-dependency aggregation. It does
not mechanically verify the mutable stamp/dependency protocol. Cancellation,
parallelism, eviction, persistence, stack-safe graph validation, and integration
with actual Agda checking remain open.

## Byte search

Implement scalar and seven-lane SWAR searches using native integers, with checked
half-open ranges, no boxed int64, endian-independent packing, exact scalar
refinement of candidate blocks, and no out-of-range reads. Check non-allocation
statically with OxCaml. Keep both variants explicit: no automatic dispatch or
speedup claim is justified yet. SWAR is not hardware SIMD.

Native differential tests passed for every needle byte, every lane position in
21-byte inputs, every subrange, and 20,000 deterministic randomized cases. The
safe Agda model proves search bounds and head matches; a bit-vector proof of the
zero-lane mask is still required before claiming full SWAR refinement.

All eight current safe specifications passed with the pinned Agda 2.8.0 oracle.
The original compiler's full upstream bootstrap suite was still running at this
point; project native tests ran with its already-built OxCaml binary.
