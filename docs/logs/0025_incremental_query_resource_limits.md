# 0025: bound incremental query visits and dependency depth

Date: 2026-12-09

Follow the resource policy by bounding the existing recursive incremental
validator. Add engine-configured limits for query visits and simultaneously
unverified derived queries. Defaults are 1,000,000 visits per public `get` and
depth 256. Nonnegative overrides are explicit constructor arguments. Each visit,
including a duplicate cached read, consumes a step. A constant cached lookup
still needs one step; an input needs no derived-query depth.

Use distinct `Resource_exhausted Work_steps` and
`Resource_exhausted Dependency_depth` exceptions. Exhaustion follows the same
unwinding path as computation failures: close readers, restore the active reader
stack, clear running flags, release depth, and restore the thread-local guard.
A failed query publishes no partial result. Completed dependencies can remain
cached. A subsequent top-level request receives a fresh work allowance; changing
an input can make a previously exhausted dynamic branch affordable.

Tests cover exact/zero/negative limits, repeated refusal, input reads with zero
derived depth, recovery after an input change, independent later evaluation,
5,000 cached queries requiring revalidation, and preservation of the existing
allocation checks. The colocated safe Agda path model proves that successful
bounded evaluation preserves values and that
empty fuel/depth refuses the corresponding visit. It does not refine callbacks,
exception unwinding, the mutable cache protocol, or native stack consumption.

These are visit/depth budgets, not preemptive timeouts or resident-memory limits.
Arbitrary computation/equality callbacks must cooperate with any future request
budget. Query-cell creation, value sizes, persistence, cancellation, and shared
workspace scheduling still need their own limits. Recursive validation remains;
callers must keep configured depth appropriate for the runtime. An iterative
validator can later support deeper bounded graphs without a native stack risk.

Replace the dependency-capture hash table with an owned 16-slot identity memo,
limited to four probes per read. Exact identity matches permit deduplication;
an empty slot can remember a newly recorded dependency. A saturated probe window
conservatively retains another dependency instead of skipping it or growing a
table. Duplicate observations preserve semantics and consume verification steps
on later invalidation. This bounds internal membership work without depending
on a noncryptographic hash's distribution. Test saturation with 80 dependencies,
a repeated colliding identity, and edits to both memoized and uncached inputs.
The model also covers unchanged-dependency duplication; it does not refine the
runtime probe implementation. A general shared hash library remains separate.
