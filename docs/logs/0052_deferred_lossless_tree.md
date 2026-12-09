# 0052: materialize the lossless tree on request

Keep the source-owned token arrays and surface declarations available after
parsing. Defer construction of the lossless green tree until a caller requests
it, then memoize the result for that surface. Existing callers still retrieve
the same bytes and reuse a tree on subsequent requests.

The source-check allocation profile identified green token construction on the
checking path. Retain the eager and deferred measurements as a worked example
of using the benchmark, including [the two binaries, all raw samples, and the
scope of the result](../benchmarks/2026_12_09_deferred_tree/README.md).
