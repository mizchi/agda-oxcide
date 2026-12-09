# Architecture

## One source of truth

The front end owns immutable UTF-8 source snapshots. Tokens refer to byte ranges
inside a snapshot rather than allocating a string per token. A lossless green
tree owns position-independent syntax; red views supply parents and absolute
offsets on demand. Formatting, diagnostics, navigation, and elaboration use this
same syntax infrastructure. Byte offsets and editor character positions are
different types and require explicit conversion.

The semantic representation is HIR: scoped dependent terms, declaration identities,
metavariables, universe constraints, and erasure information. Bidirectional
elaboration and a small checking kernel are distinct trust boundaries. Reduction
uses shared closures and environments; conversion checks reduce only as needed.
Metavariable solutions, transparency, reduction policy, and universe constraints
are dependencies of checking queries, not hidden mutable global state.

The compilation path is:

```
source snapshot -> lossless green tree / red views -> checked HIR
                                                       |
                                            Cranelift builder API
                                                       |
                                                 native object
```

Cranelift IR is constructed in memory through Rust APIs. No generated Haskell,
external compiler process, textual IR round trip, or separate serialized
intermediate language belongs in this path. Runtime representation and erasure
must be decided explicitly when lowering checked HIR. Cranelift alone does not
provide an Agda runtime, garbage collector, or dependent type checker.

## Ownership and allocation

Start with compact token arrays, immutable snapshots, arena-local identities,
append-only semantic arenas, and bounded caches. Do not intern entire files in a
process-global table. Hashes accelerate lookup; equality confirms cache identity.
Retain a source snapshot for as long as any token slice refers to it.

The Rust bridge will expose a versioned C ABI with explicit lengths, fixed-width
fields, status codes, and paired allocation/release operations. Batch each
function's lowering; never cross the FFI boundary once per token or IR instruction.
Rust panics must not unwind through OxCaml. GC-managed pointers must not escape a
call without a documented rooting or copying strategy. Backend-owned native
buffers must not alias mutable OCaml storage. Backend verification stays enabled
in validation builds.

## Incrementality and concurrency

Distinguish red/green syntax trees from red/green query validation. Queries track
their actual inputs. A changed revision is not necessarily a changed result.
Revalidate dependencies, compare results, and propagate semantic changes only.
Cache keys include compiler version, target, flags, imported interfaces, and all
checker policies that influence results. Never persist an incomplete proof as a
checked result. Cycles, cancellation, failed queries, and concurrent requests need
explicit states and tests.

Read-only snapshots can be shared between domains. Mutable arenas and elaboration
state belong to one owner until published. Work stealing and module parallelism
come after deterministic sequential behavior; parallelize independent dependency
components. A canceled edit must never publish results into a newer revision.

## Performance evidence

Measure cold and warm builds, no-op and single-declaration edits, allocation,
peak resident memory, retained cache bytes, and wall time separately. Preserve raw
samples, environment, upstream revisions, and rejected runs. Benchmark against
pinned upstream Agda with the same work and correctness outcome. Do not disable
termination, positivity, coverage, or universe checks to win a benchmark.

Scalar scanners are the portable baseline. Add SWAR and SIMD only behind exact
equivalence tests, architecture dispatch, and measured wins on representative
Unicode-heavy sources. OxCaml's current ARM SIMD limitations must not become
assumptions about the Agda language. Source reading and diagnostics must account
for short reads, exceptions, malformed UTF-8, CRLF, and EOF without a final newline.

## Proof boundary

Each implementation module has a colocated specification, laws, tests, and a
written correspondence statement. Safe Agda proofs must not use postulates,
holes, unsafe pragmas, or disabled termination/positivity checks. A proof about a
model is not a proof that hand-written OxCaml refines that model. Executable
cross-language comparisons provide additional evidence, not a replacement for
refinement. Foreign code, the compiler, OS I/O, and hardware remain explicit trust
boundaries until covered by an appropriate argument.

Phase 2 checks the repository's Agda specifications using agox and independently
compares results with pinned upstream Agda. Circular self-acceptance is not evidence
of soundness.
