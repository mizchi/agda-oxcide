# 0022: benchmark and profile allocation-sensitive workloads

Date: 2026-12-09

Add a developer-only native executable with one workload registry for timing and
allocation sampling. Keep the existing cross-library allocation tests. The new
runner statically checks the scalar, SWAR, and range comparison loops, and the
copying comparison exercises the counters and profiler with actual heap objects.
Use the bundled `Runtime_events` timestamp for elapsed time and `Gc.Memprof` for
sampled allocations. The paired workloads validate checksums outside the timing
window. The Agda model proves the checksum formula for complete input cycles
plus a prefix over natural numbers.

## Local evidence

Apple M5, 32 GiB, OxCaml 5.4.0-ox9, Dune release with `-g -O3` and
`-zero-alloc-check all`. Ran `just bench --iterations 50000 --warmup 2 --runs 11`
with workload order fixed within each batch. The table records the median and
range of elapsed nanoseconds per operation. These are synthetic inputs from the
workspace at `510e461` plus the performance tool.

| Workload | Median ns/op | Range ns/op | B/op |
| --- | ---: | ---: | ---: |
| Scalar early hit | 2.44 | 2.19–2.86 | 0.0016 |
| SWAR early hit | 6.00 | 5.54–6.22 | 0.0016 |
| Scalar late hit | 485.24 | 478.00–495.65 | 0.0016 |
| SWAR late hit | 398.62 | 392.98–414.23 | 0.0016 |
| Scalar miss | 484.36 | 479.70–496.25 | 0.0016 |
| SWAR miss | 391.99 | 386.22–400.70 | 0.0016 |
| Source range comparison | 34.58 | 33.82–35.08 | 0.0016 |
| Source copy and comparison | 9.54 | 8.88–12.77 | 64.0016 |

The checked paths measured 80 bytes per batch, consistent with fixed counter
overhead. At sampling rate 1, the 64-operation copy control recorded 512 sampled
words from `Source.slice` and the SWAR control recorded zero. macOS `sample`
resolved the scalar loop to `lib/byte_scan/byte_scan.ml`. In a separate compiler
probe, `[@zero_alloc]` rejected a function that returned `Bytes.make`.

The measured ranking depends on the match position. The copying path used less
time on the 32-byte input and added 64 heap bytes per operation. Use actual input
distributions and separate GC measurements before choosing a production default.

The workload registry exercises the infrastructure packages on synthetic inputs.
The [performance TODOs](../roadmap.md#performance-todos) track the baseline and
target design for the agx file-processing entry point once it is available.
