# Linting service

Read the same lossless tokens and formatting edits as other services. Initial
rules report trailing ASCII whitespace, missing final newline, and visible goals.
Style diagnostics carry the formatter's exact fix; goals never receive an
unchecked automatic proof. Comments and literal contents are opaque.

Keep diagnostics in source order and bound retained messages. The total count
still marks input dirty when messages are truncated, including a zero-message
budget. The safe model proves that count-based classification remains dirty;
it does not refine the scanner or implement future semantic lint rules.
