# 0023: express tests as named behaviors and preserve diagnostic context

Date: 2026-12-09

The owner requested substantially clearer tests and overall source readability.
Introduce a small repository-owned test-support package with named cases, typed
expected/actual assertions, narrow exception expectations, and suite/case context
that preserves failure backtraces. Its safe Agda model proves that failed outcomes
cannot become successful suite results; exception machinery is not mechanically
refined by that model.

Split library suites into fresh-state cases for publication, reuse, invalid
ranges, ownership, and limits. Preserve the exhaustive allocator capacity and
alignment matrix, all byte/lane/subrange scan checks, 20,000 seeded random scan
cases, 20,000-level tree traversal, and 1,001 incremental reference evaluations.
Check both byte-search implementations against an independent standard-library
reference. Source slice comparison now checks different positions and byte strings
against independent substring copies, rather than only testing reflexivity.

Add explicit equal-result object identity, equality-callback failure recovery,
and repeated-cycle detection checks. Allocation integration cases check their
result checksum as well as allocation counts, with assertions outside measured
regions. Suite relocation and automatic formatting alone do not satisfy the
readability requirement.

The owner merged mizchi's PR #1 while review was in progress. Synchronize main,
preserve the contributor commits and pinned formatter/toolchain setup, and resolve
the saved named-test changes against the new formatting baseline. The owner's
explicit direct-main instructions remain in effect; accepting the development
toolchain does not replace that delivery instruction. The owner subsequently
merged mizchi's PR #2; retain its benchmark/profile tools and use the next free
decision-log numbers.
