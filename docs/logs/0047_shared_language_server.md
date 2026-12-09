# Connect editor features to shared queries

`agx lsp` connects the owned JSON-RPC transport to the shared workspace. It
advertises only initialization/lifecycle, full-text synchronization, UTF-16
positions, versioned diagnostics, formatting, and flat document symbols.
No subprocess, textual compiler pass, or filesystem source loader is involved.

Checking and linting publish diagnostics from the same source revision.
Formatting and outlines reuse its tokens/surface queries. Tests inspect query
execution counts and physical identity after same-content updates. Changes with
goals invalidate earlier semantic success. Positions count UTF-16 units rather
than byte offsets or lexer display columns.

Stale versions cannot rewind the session. Rejected newer full-text changes
invalidate the document's synchronized state, so later requests cannot receive
an old result for new client text. Clients must reopen that document. Multiple
full snapshots in one notification validate first and publish only the last.
Signed 32-bit LSP versions are valid; the workspace no longer assumes versions
start at zero.

The implementation bounds text, frames, nesting, messages, semantic work, result
counts, and output. Notifications have no RPC replies. Invalid JSON is recoverable
when framing is intact. Lifecycle, framing, close/reopen, error recovery, Unicode,
and standalone native execution have colocated tests. The safe model records
lifecycle laws; it does not refine the native server or OS I/O.

Requests run serially. Range edits, hover, completion, proof code actions,
asynchronous cancellation, imports, and full Agda compatibility remain unimplemented.
See the [LSP 3.17 specification](https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/).
