# 0036: share formatting edits and lint origins

Date: 2026-12-09

Add formatting and lint services over the same lossless lexer. Formatting plans
bounded, ordered source edits, then renders in one forward builder pass. Initial
rules remove trailing ASCII spaces/tabs and add a final newline. Do not rewrite
indentation, line endings, comments, literal contents, or goal contents. Return
the original string when no edit is needed. Refuse malformed lexical input.

Lint reuses those exact edits as fixes and reports visible goals separately.
Goals receive no unchecked proof fix. Preserve source order, byte ranges, scalar
positions, and a bounded diagnostic list. Classification uses the total issue
count even when every diagnostic is omitted. Both services work without native
code generation or pretending that unsupported declarations have been checked.

Tests cover idempotence, opaque content, checked-identity preservation, bounds,
source origins, fixes, and diagnostic truncation. Safe models describe significant
token preservation and count-based failure classification. They do not refine the
implementations or establish complete Agda layout preservation. This first rule
set is not the full pretty-printer or the complete semantic linter.
