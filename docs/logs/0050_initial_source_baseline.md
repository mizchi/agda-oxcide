# Retain the initial source-check baseline

Record the first fresh/cached/no-op/changed source-check measurements under
`docs/benchmarks/2026_12_09_source_check/`, including all raw batches, executable
and source identity, host/toolchain metadata, and a separate allocation profile.
Use a shared Apple M5 Pro workstation; do not describe this as isolated CI data.

The changed-document path is slower and allocates more than fresh checking in
this synthetic subset. Preserve that result. Current invalidation is at document
and stage granularity; a changed file still repeats its source stages. Cached
and identical-content requests reuse completed objects and show only fixed
measurement overhead in these batches.

Use the observed tree-token and lexer-growth allocation sites to guide larger
source profiles. This initial baseline does not justify conclusions about full
Agda checking, dependent conversion cost, package builds, or relative performance
against upstream. No benchmark-driven implementation optimization is included
in this recording commit.
