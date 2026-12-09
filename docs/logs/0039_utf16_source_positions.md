# 0039: bound editor position conversion without per-query allocation

Date: 2026-12-09

Add a language-independent text index over immutable source bytes. Store line
starts/content ends and scalar-aligned UTF-16 checkpoints at a 64-byte stride.
Byte lookup uses line binary search and a direct checkpoint; reverse lookup
searches checkpoints within the line. Avoid scanning an entire long line for
every diagnostic or edit. Native queries return unboxed products/integers and
pass compile-time zero-allocation checks and measured repeated queries.

Handle CR, LF, CRLF, supplementary scalars, empty lines, and malformed bytewise
recovery explicitly. Clamp byte offsets inside a scalar/line ending backward;
strict reverse conversion rejects out-of-range positions and half-surrogate
edits. A protocol adapter can implement protocol-specific clamping before
calling this API. Bound source bytes and line count before allocating arrays.

The LSP uses code units rather than display columns; tabs count as one UTF-16
unit here. Keep this distinct from lexer scalar/tab-stop positions. Reference:
https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/#position

Tests cover every checkpoint alignment, independent standard-decoder positions,
round trips, malformed bytes, invalid ranges, and allocation. Safe unit laws do
not establish implementation refinement of the checkpoint/search code.
