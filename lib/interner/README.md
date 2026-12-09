# String interner

Each store owns its symbols and limits unique entries, retained spelling bytes,
one spelling's byte length, and collision-chain length. Defaults are 64 MiB of
spelling bytes, 1 MiB per spelling, and 64 entries per chain, alongside the
caller's entry limit. `create_with_limits` accepts explicit nonnegative limits.
Byte accounting excludes object headers and bucket storage. The entry limit
separately bounds symbol metadata and table growth.

The repository owns the bucket array, growth policy, hashing, and exact lookup.
Hashing reads source slices directly and checks the spelling limit first. Equal
spellings reuse the same symbol object; only misses copy bytes. Cached hashes
avoid comparing unrelated spellings in a chain. Every match still requires exact
length and byte equality. Chain limits cover all entries assigned to a bucket,
including different full hashes with the same bucket index. They do not rely on
random seeding or cryptographic collision resistance.

Buckets double on demand and split existing chains. Growth builds a replacement
before publishing it. Lookups scan at most the configured chain limit; growth
can still take linear time in the existing entry count. Refusing an insertion
preserves existing symbols and both counters, including when growth preceded the
refusal. Hits remain available when entry and retained-byte budgets are full.
A resource failure is distinct from an invalid source range and from a semantic
error. There is no global symbol pool or reset that changes published meanings.

Symbols expose owner-checked dense indices assigned on successful insertion.
Resolution can use direct slots without introducing another name hash table.

`interner.agda` proves canonical insertion and identity preservation in a list
model, plus quota monotonicity and credit preservation on refusal. These are
model laws, not a refinement proof of OxCaml machine arithmetic, bucket indexing,
resizing, allocation failure behavior, or end-to-end denial-of-service resistance.
Named tests cover byte preservation, owners, growth, quotas, collision refusal,
retry, and boundary arithmetic. The allocation integration test also checks that
repeated hits have no per-operation allocation.
