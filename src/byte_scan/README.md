# Byte scanning

The scalar and seven-lane SWAR searches share range and miss semantics. Both are
checked with OxCaml's non-allocation analysis. SWAR packs seven bytes into the
native 63-bit integer and uses a zero-lane mask to skip nonmatching groups. Exact
scalar refinement resolves candidate blocks and tails. It is endian independent
and reads only within validated ranges. It is not a hardware SIMD implementation.

`byte_scan.agda` proves properties of the scalar search model, including that a
reported match lies within the source. The bit-vector zero-lane identity and its
machine-integer refinement are not yet proved. Exhaustive target-byte/lane/range
tests and randomized differential cases compare the SWAR implementation to the
scalar implementation, including high bytes and NUL.

There is deliberately no automatic architecture dispatch or speed claim yet.
Representative benchmarks must justify selecting SWAR over scalar. Future SIMD
backends must retain this same oracle and pass target-specific validation.
