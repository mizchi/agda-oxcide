# Text positions

Map immutable source bytes to zero-based UTF-16 positions and back. Keep line
starts/content ends plus scalar-aligned checkpoints every 64 bytes. Queries use
binary search and bounded decoding around a checkpoint instead of rescanning a
long line. Both conversion entrypoints return unboxed results and have checked
zero-allocation contracts.

CR, LF, and CRLF are explicit line endings. Byte positions inside a scalar or
line ending clamp backward; reverse conversion rejects positions outside a line
or splitting a surrogate pair. Malformed source bytes each occupy one recovery
unit without rewriting the source. Protocol adapters may apply their own
out-of-range policy before calling this strict API.

Source bytes and line count are bounded. Tests check every byte alignment around
checkpoints, seeded Unicode boundaries against the standard decoder, malformed
bytes, empty lines, and 100,000 allocation-measured round trips. The safe model
records unit/recovery conventions, not binary-search or checkpoint refinement.
