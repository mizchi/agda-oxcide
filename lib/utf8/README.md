# UTF-8

Decode RFC 3629 scalars into an unboxed product and encode into caller-owned
storage without per-scalar allocation. Validate scalar/range bounds before writes.
Bounds are checked before reading continuation bytes. Malformed input reports
scalar -1 with width one, so syntax storage can preserve and diagnose each byte.
The whitespace predicate uses the Unicode White_Space code points.

Tests exhaust every valid scalar against the bundled standard encoder, compare
seeded arbitrary byte sequences with its decoder, and reject overlong encodings,
surrogates, truncation, and values outside Unicode. The safe Agda model proves
progress for supported widths and bytewise recovery; it does not refine the
bit-level decoder. This module depends only on the bundled runtime.
