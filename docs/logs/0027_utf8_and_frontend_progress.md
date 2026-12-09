# 0027: move from infrastructure to an executable front end

Date: 2026-12-09

The owner requested sustained implementation, small direct-main commits, and
continued work while CI runs. Implement actual source processing and dependent
checking next. Push locally verified slices without waiting for each CI run
before starting the next slice; still verify the final source revision in CI.

Start with a repository-owned RFC 3629 decoder returning an unboxed product.
Malformed input consumes one byte, never loses source bytes, and never becomes a
replacement character accepted by semantic checking. Exhaust every valid Unicode
scalar against the bundled standard encoder and compare arbitrary byte sequences
with its decoder. The safe model establishes width/recovery progress only, not a
bit-level refinement proof.

Build a lossless token store borrowing immutable source bytes, followed by typed
surface views and a checking kernel. Preserve trivia, byte origins, malformed
input, and layout information. Unsupported declarations and incomplete goals must
fail checking explicitly. No subprocess invocation of upstream Agda belongs in
agx; upstream remains an independent test oracle.

References describe the language and encoding, not imported implementation code:

- https://www.rfc-editor.org/rfc/rfc3629.html
- https://agda.readthedocs.io/en/v2.8.0/language/lexical-structure.html
- https://agda.readthedocs.io/en/v2.8.0/language/function-types.html
