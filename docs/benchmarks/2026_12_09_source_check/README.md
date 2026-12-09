# Initial source-check baseline

Code: `1b46155773ec5e40e574a73e9f39cb529938125d`. Native release build on an Apple
M5 Pro, Darwin arm64. The [environment](environment.json) records versions,
arguments, and the executable hash. [Raw samples](samples.csv) retain all 132
batches across 12 workloads; no measured batch was discarded. Timing uses 20,000
operations per batch, two warmup batches, and eleven measured batches. Setup,
checksum validation, and CSV printing are outside the timed region.

The source cases cycle through one, two, three, and four universe-valued
definitions. Values and annotations change together in the changed case; the
same declaration-count checksum is required for every scenario.

| Workload | Median ns/op | Min–max ns/op | Median allocated bytes/op |
| --- | ---: | ---: | ---: |
| Fresh source check | 3,621.29 | 3,572.82–3,788.41 | 8,516.004 |
| Cached document read | 12.80 | 12.56–13.17 | 0.004 |
| Identical-content version update | 23.21 | 22.94–23.68 | 0.004 |
| Changed document check | 4,023.70 | 3,935.65–4,362.58 | 9,552.004 |

The 0.004 bytes/op observations are 80 bytes of fixed overhead per batch. They
are runtime observations on these inputs, not compile-time allocation contracts
for every path through the query engine. The changed path is slower and
allocates more than fresh checking in this workload. Document-level invalidation
currently recomputes scanning, parsing, and checking and adds query bookkeeping;
it does not yet reuse unaffected declarations inside the changed file.
The changed workload also includes an alternative snapshot with longer universe
spellings; the difference does not isolate query-engine overhead.

[Allocation stacks](allocation_profile.txt) come from a separate fresh-check
run, outside timing. Sampling used probability 0.001 and recorded 10,666 sampled
words. Tree token construction and lexer array growth appear among the largest
recorded sites. This is a reason to investigate their layout and sizing on larger
sources, not evidence that dependent conversion is cheap on real programs.

This is a small synthetic baseline on a shared workstation without CPU affinity
or frequency control. It does not measure cold process startup, I/O, imports,
metavariables, larger proofs, full packages, or peak RSS, and makes no speed claim
against upstream Agda. Cached reads and changed checks perform different work;
their ratio is not a compiler speedup.
