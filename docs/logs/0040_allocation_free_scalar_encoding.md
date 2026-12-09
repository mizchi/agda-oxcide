# 0040: encode protocol scalars into caller-owned bytes

Date: 2026-12-09

Extend the owned UTF-8 codec with a checked zero-allocation encoder. Write into
caller-owned storage after validating the scalar and complete destination range.
Protocol escape decoding can reuse four bytes without allocating a temporary
string for each escaped scalar. Reject surrogates and out-of-range values.

Exhaust every valid Unicode scalar against the bundled standard encoder and
exercise every surrogate rejection. Existing width/progress laws remain model
laws, not bit-level encoder refinement. The implementation is original MIT code;
no external codec or JSON package is introduced.
