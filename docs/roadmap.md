# Delivery and acceptance

## Phase 1: compatibility

1. Establish pinned developer tools, deterministic test discovery, a source and
   syntax foundation, and colocated safe Agda proofs.
2. Vendor pinned forks/snapshots under `tests/_fixtures/git/`; keep project-authored
   positive and negative cases under `tests/_fixtures/owned/`. Preserve licenses,
   provenance, upstream revisions, entrypoints, options, and dependency versions.
3. Implement Agda syntax and layout, imports, dependent elaboration, conversion,
   unification, universe solving, coverage, positivity, termination, records,
   modules, instances, rewriting, reflection, and the cubical features required by
   the selected corpus. Unsupported features are diagnostics, never silent passes.
4. Implement formatting and native lowering using shared infrastructure. Test
   formatting for idempotence, comments, layout, and preservation of meaning.
5. Complete `agx check`, `build`, `run`, `fmt`, `test`, `bench`, and project/package
   workflows; provide standalone platform releases and installation integrity checks.
6. Pass the full pinned corpus with matching upstream outcomes, run executable
   behavior comparisons, and measure cold/warm/edit performance and memory.

An upstream-Agda pass establishes the oracle baseline only. Tokenization,
formatting, or parsing a package does not mean agx supports that package. Each
stage records its own result; missing stages fail the completion gate.

### Performance TODOs

- [ ] Establish an agx baseline once its file-processing entry point can handle
  selected pinned Agda fixtures. Profile that entry point and measure each
  implemented stage on cold runs, warm runs, and single-file edits. Record the
  fixture revision, build profile, machine, accepted results and diagnostics,
  and raw samples for elapsed time, CPU time, heap allocation, and peak RSS.
  Record upstream Agda separately on equivalent completed workloads.
- [ ] Design performance targets after measuring the baseline. Set budgets for
  cold checking, tail latency after edits, and memory on each reference
  platform. Identify the hot functions that need compile-time `[@zero_alloc]`
  contracts. Set regression tolerances using measured run-to-run variation.

## Phase 2: specification self-hosting

Check every colocated Agda specification with agx. Retain independent upstream
checking, negative soundness cases, and implementation correspondence evidence.
Do not bootstrap by allowing unresolved goals or trusting saved interfaces.

## Phase 3: measured optimization

Optimize the established workloads with allocation control, compact arenas,
sharing, lazy conversion, incremental queries, SWAR/SIMD, parallel scheduling,
and I/O improvements. Preserve soundness, compatibility, deterministic diagnostics,
and public runtime behavior. Every optimization needs a reproducer, a relevant
proof/equivalence argument, and raw before/after measurements.

Performance-sensitive data structures and ownership are designed in Phase 1;
Phase 3 is not permission to defer them.
