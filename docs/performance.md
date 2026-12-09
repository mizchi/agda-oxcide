# Allocation and timing measurements

## Project metrics

| User operation | Measurements | First benchmark coverage |
| --- | --- | --- |
| Check a file from the CLI | Fresh-process wall and CPU time, peak RSS, exit status, and accepted declarations | The owned identity module and a deterministic module with 128 dependent definitions |
| Process source in an existing session | Time, heap allocation, and work for scanning, parsing, elaboration with type checking, and the entire source-to-check path | Each stage plus the full check on the generated module |
| Query again or edit a document | Median and tail latency, heap allocation, and the number of scan, parse, and check executions | Cached check, byte-identical replacement, and one edited definition through `Workspace` |
| Format, lint, or fill a goal | Time and allocation per request, output edits or diagnostics, search work, and whether proof candidates pass type checking | Add representative fixtures and validate their output before timing |
| Serve editor requests | Request latency, bytes processed, canceled work, and validated cache reuse | Add open, change, and diagnostics round trips through the native language server |
| Maintain a long editing session | Peak RSS, live heap after full collection, bytes retained by caches, and resource refusals as documents and revisions accumulate | Track once a representative long-lived workload is available |
| Check a project and build or run it | Equivalent upstream outcomes, cold and warm project time, single-file edit latency, peak RSS, and per-stage CPU and allocation. Add lowering time, artifact size, and runtime for native builds | Add when the corresponding Agda package and native workflows are implemented |

Correctness is a condition of every comparison. CLI samples require the expected
exit status and declaration count. In-process samples check their result counts.
Workspace samples record the scan, parse, and check execution counts. Repeated
requests at the same contents must leave all three counters unchanged. A changed
revision must return a result owned by that source. The edited fixture changes
one definition and measures the current whole-document recheck with the two
source snapshots prepared before timing. Keep diagnostic and rejection cases in
the correctness suite. Compare against upstream Agda once both tools complete
the same workload.

## Continuous collection

From the checkout, run `just benchmark` with Node.js 24 and `/usr/bin/time`
available on Linux or macOS. The recipe uses only Node's bundled modules and
builds both binaries in the native release profile before measuring. Raw CSV, a
Markdown summary, the generated fixture, and JSON metadata go into a timestamped
directory under `.tools/benchmarks/`. Use `just benchmark path/to/results` for
another destination outside tracked source directories.

| Output | Sample | Memory metric |
| --- | --- | --- |
| `cli.csv` | One fresh `agx check` process for wall time and a paired process for CPU time and peak RSS, after three warmups per fixture | Per-process peak RSS in bytes |
| `agda.csv` | One batch per source stage and document query, with time divided by operations in the summary | OCaml heap bytes allocated per operation |
| `edits.csv` | One source replacement and recheck per sample, after warmup | OCaml heap bytes allocated per edit |
| `small.csv` | One batch per primitive or 1–4 declaration source-check workload | OCaml heap bytes allocated per operation |

The x64 verification job collects the same suite after checks on successful
pushes and manual CI runs on `main`. The job summary shows the medians and p95,
and the `verification-x64-<sha>` artifact retains raw samples, toolchain, runner
environment, and fixture identities for 30 days. PR CI runs the benchmark's
correctness smoke test. Full sampling has no timing threshold.

The CLI runs with the OS page cache warmed normally. The resource measurement
invokes `/usr/bin/time` separately from the direct wall sample. Its CPU clock
output is quantized to 10 ms and may be zero on small files. Use the native
in-process CPU samples to compare work at shorter timescales.

Keep the [initial source-check baseline](benchmarks/2026_12_09_source_check/README.md)
as the reference for the small workloads. Compare the continuous x64 samples
within each workload and runner configuration before setting budgets.

Compare matching fixture hashes, profile, compiler, runner, and measurement
scope. The p95 for batched workloads describes the distribution of batch
averages. The p95 for `edits.csv` describes individual edits. Use raw samples
to assess noise and set budgets only after collecting repeated reference runs.

The performance executable uses native OxCaml with `-O3`, `-g`, and
`-zero-alloc-check all`. `just bench-agda` runs just the production checking
stages and workspace workloads. To locate allocations for a checking stage,
run `just profile agda_check --iterations 64`.
See the [deferred lossless tree example](benchmarks/2026_12_09_deferred_tree/README.md)
for a comparison with the workload and release profile held constant.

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
run it directly. The primitive and small source-check workloads use deterministic
synthetic inputs.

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
