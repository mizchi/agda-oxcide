# Deferred lossless tree construction

The source checker reads tokens and typed surface views. The deferred build
keeps those views and materializes the same lossless green tree the first time
a caller requests `Surface.tree`. A later request reuses that tree.

Both native release binaries checked the same 128-definition Agda source in
process. Each binary ran four times on an Apple M5, in alternating order with
the other binary. Each invocation ran 15 measured batches of 128 checks after
three warmup batches. Every batch verified a checksum of 16,384 declarations.
[Environment and executable identities](environment.json) and [all 120 raw
batches](samples.csv) are retained.

| Variant | Wall median (ms/check) | Run median range (ms/check) | CPU median (ms/check) | Allocated bytes/check |
| --- | ---: | ---: | ---: | ---: |
| Eager tree | 0.660 | 0.653–0.684 | 0.660 | 1,338,473 |
| Deferred tree | 0.370 | 0.366–0.375 | 0.370 | 907,257 |

The table reports the median of the per-invocation medians. The deferred build
used about 44% less wall time and 32% less OCaml heap allocation on this workload.
It measures the path that checks source without requesting the green tree.
Consumers that request the tree still pay its first construction cost. The
surface tests check byte-for-byte reconstruction and reuse on repeated access.

Build each revision with the native release profile, then run its executable
directly with the same options:

```sh
_build/default/tools/performance.exe bench-agda agda_check --iterations 128 --warmup 3 --runs 15
```
