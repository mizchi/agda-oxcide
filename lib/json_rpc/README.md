# JSON-RPC transport

Read and write Content-Length frames over buffered standard-library channels.
Lengths count UTF-8 bytes. Headers, fields, and bodies have explicit caps;
duplicate lengths, unsupported character encodings, overflow, bare line endings,
and truncated frames fail. A malformed frame ends the transport rather than
guessing the next boundary.

Envelope helpers decode one request, distinguish notifications by an absent ID,
and retain exact numeric ID lexemes. They do not dispatch batch calls or
interpret response messages. JSON parsing is owned by `lib/json`; no third-party
runtime package is involved.
