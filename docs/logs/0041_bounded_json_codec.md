# Bounded JSON codec

The language server needs JSON without introducing a third-party OCaml runtime
dependency. `lib/json` owns its RFC 8259 codec and uses the shared UTF-8 decoder,
scalar encoder, and byte builder. It does not import another implementation.

Numbers retain their exact lexemes. JSON-RPC request IDs must survive values
beyond the machine integer range without floating-point rounding. Protocol
integer fields use a separate, strict machine-integer conversion.

Strings reject malformed UTF-8, unescaped controls, and unpaired UTF-16
surrogates. Escaped strings build into one bounded buffer, copying unchanged
spans; unescaped strings copy once. Object order and duplicates survive parsing.
Member lookup rejects duplicate occurrences of the requested decoded field,
including differently escaped spellings of the same name.

Input bytes, output bytes, value/key count, nesting depth, and member lookup work
have independent limits. Native tests cover grammar rejection, all control
characters, surrogate pairs, truncated prefixes, numeric identity, resource
boundaries, and 5,000 arbitrary byte strings. The colocated Agda model proves
fuel laws; it is not a proof of native parser/serializer refinement.

References: [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259) and the
[JSON-RPC 2.0 specification](https://www.jsonrpc.org/specification).
