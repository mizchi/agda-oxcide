# String interner

Each store owns its symbols and caps the number of unique spellings. Hashing reads
source slices directly; equal spellings reuse the same symbol object. Only misses
copy bytes. Hash matches are always checked by exact length and byte equality.
Randomized hashing avoids deterministic table layout, but this first implementation
does not establish adversarial collision resistance or constant-time lookup.
Stores are single-owner; there is no process-global symbol pool or reset that can
silently change a published symbol's meaning.

`interner.agda` proves that model insertion establishes lookup and that a hit
preserves the existing table and identity. It does not prove that the OxCaml
hash table refines the model. Tests check canonicalization across source positions, all byte values,
empty spellings, capacity behavior, and owner rejection. A complete refinement
and a worst-case collision strategy remain open.
