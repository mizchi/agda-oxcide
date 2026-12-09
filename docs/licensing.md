# Licensing and provenance

## Project code

The owner selected MIT for original agx code; the root `LICENSE` contains the
grant. This grant does not relicense external fixtures or dependencies. No
production implementation has been copied from upstream Agda or from the fixtures.

## Compatibility fixtures

Keep external repositories in `tests/_fixtures/git/` as revision-pinned gitlinks.
Preserve original filenames, license texts, copyright notices, and per-file
exceptions. The manifest records the inspected revision and notice digests.
Reassess notices when a revision changes. A repository's headline license is
insufficient evidence for every file it contains.

The standard library's `LICENCE` contains its permission grant and contributor
copyrights. Cubical's `LICENSE` explicitly identifies per-file exceptions; its
reflection tactic carries a BSD-3-Clause notice. Neither fixture is linked into
the agx executable, relicensed, or copied into the production source tree.

## Developer tools and the future native executable

OxCaml's pinned `LICENSE` distinguishes the OCaml Core System's LGPL-2.1 terms
and linking exception from Jane Street-only files under MIT. Inspect the actual
runtime components included in a standalone executable and preserve their notices.
Using the compiler during development is different from redistributing it.

Cranelift is planned but not yet a dependency. Its upstream license is Apache-2.0
with the LLVM exception. The complete transitive Cargo graph, build dependencies,
target-specific dependencies, and bundled code must be inventoried when the bridge
is introduced; the top-level crate's license alone does not cover that graph.

Upstream Agda is an independent test oracle. Do not copy its implementation into
agx. Its role as an external development tool must stay separate from distributed
runtime components.

Before publishing a native release, retain the exact dependency lockfiles,
source revisions, license texts, required notices, and an artifact-specific
inventory. No native release or package license audit has been completed yet.
