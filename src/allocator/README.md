# Byte allocator

The arena owns a fixed byte slab. Allocation rounds the cursor up to a power-of-two
alignment, checks capacity using subtraction, and publishes an **unboxed** OxCaml
record handle. The allocation fast path creates no heap object; `zero_alloc` checks
this at native compile time. Handles contain an owner, generation, offset, and
length. Reset advances the generation without clearing bytes; newly allocated
storage must be initialized before its contents are treated as meaningful.

Every access validates ownership, generation, and range. `copy` returns independent
immutable storage. The arena is single-owner and is not a concurrent allocator.
It does not store OCaml objects or promise actual machine-address alignment for
FFI/SIMD: alignment refers to byte offsets within the slab.

`allocator.agda` models capacity evidence and proves that advancing a generation makes
an old generation invalid. It does not yet derive the bitwise alignment formula,
prove absence of machine-integer overflow, or refine the native implementation.
Tests enumerate capacities, offsets, sizes, and alignments against an independent
division-based reference and cover reset, ownership, failed-allocation atomicity,
and invalid accesses.
