# Language server

Run `agx lsp` with a client's standard input/output transport. The serial session
implements initialization, shutdown, full-text open/change/close synchronization,
versioned check/lint diagnostics, formatting edits, flat document symbols, and
checked proof code actions for clients supporting versioned document edits.
Every feature reads the shared document queries. UTF-16 ranges come from the
owned text index. Protocol output contains framed JSON only.

Full-text changes replace the source once, even when a notification contains
several full snapshots. Stale versions are ignored. A rejected newer update
invalidates the document's synchronized state: reopen it before requesting
analysis. Closing clears diagnostics. Document versions use signed LSP integers.

Frames, JSON, document storage, semantic work, result count, diagnostic text,
and response output have explicit limits. Invalid JSON can recover at the next
frame; malformed framing cannot. Unsupported requests return method errors.

Proof actions reuse the document's proof query and return an edit for its exact
version only after all proposed goal replacements pass ordinary type checking.
The server never applies the edit itself. Clients must support code-action
literals and versioned `documentChanges`; otherwise this capability is omitted.
Search and output limits apply even when no candidate is found.

Only implemented capabilities are advertised. This is an initial server for the
documented dependent-function subset. Hover, completion, imports,
range-edit synchronization, asynchronous scheduling, and preemptive cancellation
are not implemented. The serial loop completes one bounded request before the
next; it does not advertise or claim asynchronous cancellation.

The colocated safe model records exit-state laws. Native protocol tests and the
entrypoint's standalone subprocess test provide additional evidence, not a proof
of protocol or I/O refinement.
