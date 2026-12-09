# Source snapshots

`source.ml` implements immutable byte strings, checked half-open slices, allocation-
free slice comparison, and replacement. It deliberately preserves malformed UTF-8.
Every published string owns immutable storage. A replacement copies the source
once; persistent chunked storage is a future optimization requiring its own laws.

`source.agda` proves reconstruction, no-op replacement, and whole-source
replacement for a sequence model. The OxCaml tests enumerate valid and invalid
cuts, embedded NUL, malformed bytes, Unicode, CRLF, empty input, and overflowing
indices against the same take/insert/drop specification. The model saturates cuts;
OxCaml rejects invalid cuts before copying. No machine-checked refinement of
OxCaml's allocator, integer representation, or `Bytes.blit_string` is claimed.
