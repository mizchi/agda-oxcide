# Document workspace

Keep a bounded collection of versioned source documents with typed dependency
queries for scanning, surface parsing, checking, proving, formatting, linting,
and UTF-16 positions. Equal source text reuses published objects; edits invalidate
the stages that read that document. All workflows retain the same token owner.

Versions increase strictly while a document is open. Rejected changes preserve
the last accepted snapshot. Closing invalidates external handles and drops the
session's reference to its graph; reopening starts fresh. Read-only URI lookup
does not allocate an identity for an unknown document.

Limits cover open documents, lifetime URI identities, URI bytes, current source
bytes, query visits, and semantic work. Cache overhead is additional to the
source-byte quota. Queries are sequential and invalidation is at document/stage
granularity. Imports, declaration-level reuse, parallel scheduling, and a range
edit buffer are not implemented yet.
