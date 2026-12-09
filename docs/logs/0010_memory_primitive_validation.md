# 0010: validate owned memory primitives under OxCaml

Date: 2026-12-09

## Changes

Implement a single-owner byte bump arena with unboxed owner/generation/range
handles, a reusable string builder with independent published strings, and a
capacity-bounded source-slice interner that copies only on misses. Add safe Agda
models beside each implementation and document their exact proof boundaries.
The arena aligns offsets, not the physical address of an OCaml byte slab; it is
not suitable for fabricating objects or promising aligned SIMD/FFI pointers.

## Native validation

Compiler: pinned OxCaml 5.4.0+ox, revision
5b5f19c242ee617ba50e88a43d89fb45afb744bd, aarch64 macOS. Library native compilation
uses `-O3 -zero-alloc-check all`, without zero-allocation assumptions. The compiler
binary was available while its separate upstream Nix test suite was still running.

Native suites passed for source edits, tree reconstruction/queries, arena
capacity/alignment/ownership/generations, builder growth/publication/limits, and
interner byte preservation/canonicalization/owners/limits. All six current safe
Agda specifications also passed with upstream Agda 2.8.0.

Dynamic allocation measurements use 100,000 operations per case and retain a
checksum to keep work observable. `Gc.allocated_bytes` includes measurement
overhead; these are allocation measurements, not timing or throughput benchmarks.

| Operation | Before | After |
| --- | ---: | ---: |
| Source slice comparison | 80 bytes | 80 bytes |
| Unboxed bump handle | 80 bytes | 80 bytes |
| Builder capacity reuse | 80 bytes | 80 bytes |
| Interner existing spelling | 8,800,080 bytes | 80 bytes |

The original interner's captured recursive closure allocated 88 bytes per lookup.
Moving lookup to a top-level checked non-allocating helper removed that allocation
in this workload. Preserve a test that rejects even one word per operation;
do not generalize this result to misses, arena creation, tree queries, or full
Agda checking. No full-toolchain speed comparison has been made.

## Remaining work

The proof models are not complete implementation refinements. Arena bitwise
alignment, machine integers, hash table behavior, and runtime allocation remain
explicit obligations. Interner capacity currently bounds unique spellings,
not their total bytes; adding a byte budget and a worst-case collision policy is
required before treating it as an adversarial-input resource guarantee.
