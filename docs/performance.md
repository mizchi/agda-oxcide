# Allocation and timing measurements

Use the compile-time allocation contracts on hot functions and measure specific
workloads separately. The performance executable uses native OxCaml with `-O3`,
`-g`, and `-zero-alloc-check all`. It uses repository-owned libraries and the
compiler's bundled `Runtime_events` library.

## Allocation contracts

- Use `[@zero_alloc]` for a hot function and put the contract in its interface
  when callers across modules need it. The checker analyzes OCaml heap
  allocation and GC-triggering operations. Local stack allocation is allowed.
- Use `strict` when the contract must include all exceptional paths. The default
  check permits allocation on paths that escape by raising with a backtrace. Use
  `opt` when the contract relies on optimization and build with
  `-zero-alloc-check all` to enforce it. Keep `assume` out of measured hot paths.
- Treat a runtime allocation delta as evidence about the exercised input. The
  native `allocation_test` remains the regression check for the existing hot
  paths. The performance smoke test also compares two algorithms on identical
  input and exercises a copying operation to verify that allocation is visible.
  [OxCaml allocation checker](https://oxcaml.org/documentation/miscellaneous-extensions/zero_alloc_check/)

## Benchmark

```sh
just bench
just bench scan_swar_late --iterations 50000 --warmup 2 --runs 11
just bench check_fresh --iterations 10000 --warmup 2 --runs 11
just bench check_changed --iterations 10000 --warmup 2 --runs 11
```

`just bench` emits CSV with one row per measured batch. The paired scalar and
SWAR cases search four 1 KiB buffers for an early hit, a late hit, or a miss.
`source_equal` uses `Source.equal_slice` on 32-byte ranges. `source_copy` uses
`Source.slice` and `String.equal` on the same equal and unequal inputs. Timing
therefore includes the comparison implementation as well as copying. The copy
path serves as an allocation control. Both paths check the expected checksum
for each batch. Input setup, warmup, checksum validation, and CSV output sit
outside the timed window.

Four checking cases exercise one through four universe-valued definitions in
the implemented source subset. `check_fresh` constructs new syntax and checked
state for each operation. `check_cached` reads prechecked document queries.
`check_noop_update` advances a document version using identical text stored in a
distinct string. `check_changed` alternates two checked source snapshots with
different universe annotations and values. Each case has isolated document
state and checks its declaration-count checksum. These measure different work;
their ratios are not an upstream Agda speed comparison. A fresh state here is
not a cold process, filesystem, package build, or representative Agda corpus.

Elapsed nanoseconds come from the monotonic runtime timestamp. The process CPU
clock is recorded separately as `cpu_ns`. The `Gc.allocated_bytes` delta is
divided by the number of operations to compute `bytes_per_op`. These counters
include fixed measurement overhead. Report the batch size alongside bytes per
operation and check that a near-zero result trends toward zero as batch size
increases. [Runtime timestamp](https://ocaml.org/manual/5.4/api/Runtime_events.Timestamp.html) · [GC counters](https://ocaml.org/manual/5.4/api/Gc.html)

For comparisons, keep the compiler, flags, inputs, host, and GC settings fixed.
Keep raw batches and checksums and compare medians and spread for the same
workload. Use longer batches if the measurement overhead is visible. To compare
different revisions without timing Dune or Nix startup, prebuild each binary and
run it directly. The benchmark measures synthetic infrastructure operations.

## Allocation profiler

```sh
just profile source_copy --iterations 100000 --sampling-rate 0.01
just profile source_copy --iterations 64 --sampling-rate 1
```

`Gc.Memprof` counts sampled heap words by allocation stack and heap. The tool
adds up `n_samples` and resolves stack frames after sampling stops. The examples
show a sampled run and a small control run with every word eligible. Keep
sampling separate from timing because the callbacks affect execution. Zero
samples at a fractional rate can occur when there are allocations. Use the
allocation delta and compile-time contract when checking a zero-allocation path.
The profiler runs a single domain and reports allocation sites. [OCaml Memprof](https://ocaml.org/manual/5.4/api/Gc.Memprof.html)

For CPU stacks, use the optimized binary with debug information. On Linux, for
example, record a sufficiently long batch directly with `perf`.

```sh
nix develop --command opam exec --switch=. -- dune build --profile release tools/performance.exe
perf record --call-graph dwarf -o .tools/performance_cpu.data -- \
  _build/default/tools/performance.exe bench scan_scalar_late \
  --iterations 2000000 --warmup 0 --runs 3
```

On macOS the same binary works with the Instruments Time Profiler or `sample`.
[OCaml profiling guide](https://ocaml.org/docs/profiling)
