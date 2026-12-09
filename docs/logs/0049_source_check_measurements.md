# Measure fresh, cached, unchanged, and changed checking

Extend the existing native benchmark and allocation profiler to exercise the
source checker and shared document queries. Keep four separate workloads:
fresh source checking, a cached read, an identical-content version update, and a
real source change. Each cycles over one through four checked declarations.
Changed snapshots alternate universe annotations and values. The no-op case
compares distinct strings with equal bytes rather than only pointer identity.

The scenarios have isolated document state. Input construction and prewarming
are outside the measured window. Every batch validates its checksum; smoke tests
also require fresh/changed cases to expose allocation and cached/no-op cases to
stay within fixed measurement overhead. The existing Agda checksum law applies
to the new input cycles. It does not refine checking or machine arithmetic.

These are initial synthetic source-subset measurements. They do not establish
package compatibility, cold process performance, declaration-level reuse, or a
speedup over upstream Agda. Preserve raw timing/allocation batches and profile
real source checking before choosing optimizations.
