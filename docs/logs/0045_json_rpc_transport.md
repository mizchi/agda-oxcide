# Bounded editor transport

`lib/json_rpc` owns Content-Length framing and JSON-RPC request envelopes for the
editor service. Buffered channels handle short body reads; EOF is clean only
before a new frame. Header bytes, header count, numeric length accumulation,
body allocation, and output bytes have independent limits. All header parsing
occurs before allocating the body. Conflicting lengths fail closed.

Envelope decoding distinguishes notifications from requests, preserves exact
IDs, and rejects duplicate decoded envelope members. This initial API dispatches
neither batches nor server-originated requests. Native tests exercise Unicode
byte counts, adjacent/empty frames, every truncated prefix, malformed headers,
encoding refusal, large IDs, and resource boundaries. The colocated safe model
states notification/identity laws; it does not refine I/O or native decoding.

References: [JSON-RPC 2.0](https://www.jsonrpc.org/specification) and the
[LSP specification](https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/).
