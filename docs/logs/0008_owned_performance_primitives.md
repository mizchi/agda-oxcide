# 0008: implement performance primitives with explicit ownership

Date: 2026-12-09

The owner authorized implementing SIMD support, a string interner, a string
builder, and a bump allocator rather than relying on external libraries for these
foundations. Implement only primitives with a concrete consumer and documented
lifetime, capacity, overflow, and reset behavior. Keep each module's interface,
implementation, safe Agda model, and tests aligned by basename.

Use OxCaml's checked `zero_alloc` annotations for non-allocating hot functions;
do not replace checks with `assume`. Enable optimized native checking explicitly.
Complement static checks with dynamic allocation measurements. For native
vectorization, retain scalar equivalence oracles and distinguish SWAR from SIMD.
The current ARM target does not imply that OxCaml's x86 SIMD extension is portable.

A bump allocator must not make GC-managed values out of arbitrary byte storage.
Start with explicitly owned byte slabs, checked alignment and bounds, and handles
that reject stale generations after reset and foreign owners. This is a byte
arena, not a replacement for the OCaml garbage collector. Publish immutable
snapshots only after separating them from mutable arena storage.

Reference: https://oxcaml.org/documentation/miscellaneous-extensions/zero_alloc_check/
