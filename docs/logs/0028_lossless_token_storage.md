# 0028: scan source into bounded, lossless token arrays

Date: 2026-12-09

Implement an owned lexer over the immutable source snapshot. Store kinds,
byte ranges, and scalar line/column positions in growing parallel arrays.
Unboxed token access avoids allocating a token object on every parser lookup.
Only explicit text access copies spelling bytes. Green leaves borrow the same
snapshot, and every concrete token has positive width. EOF is a virtual view.

Recognize maximal Agda names: punctuation such as equals or arrows inside a name
must not split it into unrelated tokens. Dispatch reserved words by byte length
and confirm exact bytes. Keep pragmas and holes separate from ignorable trivia.
Nested comment/hole scanning is iterative, with explicit depth limits. Preserve
malformed input and cap retained diagnostics without hiding the failure state.

Tests partition/reconstruct all single bytes and seeded arbitrary input, exercise
comments, holes, quoting, BOM, tabs, CRLF, Unicode, name boundaries, and resource
limits. Long token runs have a fixed allocation ceiling independent of byte
length. The safe model describes reconstruction and bytewise recovery; it does
not refine the mutable array implementation.

This is the first lexical slice, not complete language acceptance. Numeric
separators, floats, literal escape validation, mixfix resolution, and complete
layout conformance still need surface/semantic implementation and oracle tests.
Use the Agda 2.8 lexical reference linked in decision 0027; no upstream lexer
implementation was copied.
