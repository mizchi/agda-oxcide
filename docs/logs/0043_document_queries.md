# Persistent document queries

`services/workspace` owns one bounded, single-owner document session. Each open
document has typed incremental inputs and queries for tokens, surface views,
checking, proof search, formatting edits, lint, and UTF-16 indexing. The
callbacks capture immutable limits and read source dependencies through the
query reader. Request versions are transport metadata, not hidden query inputs.

Equal full-text updates preserve published source identity. An unrelated file
update does not rerun analysis. Changed text replaces source-owned results;
equality is deliberately not based only on declaration counts or diagnostics,
which would retain stale byte origins. Every semantic query still uses the
checking kernel. A failed check never returns an earlier successful snapshot.

Open documents, lifetime URI identities, URI spelling bytes, source bytes per
document, aggregate current source bytes, and semantic work have separate caps.
The aggregate source quota is not a claim about total process memory: bounded
token arrays, query caches, and old stage results add overhead. Closing drops
the session's references to that query graph. External handles become invalid.
Reopening creates a new graph; it does not revive old semantic results.

The interner now provides read-only lookup so unknown URIs do not consume
identity capacity. Unit tests verify physical reuse, execution counts, error
recovery, stale-version rejection, close/reopen behavior, ownership, byte caps,
and Unicode positions. The Agda model proves abstract version laws, not native
query-engine refinement.

The initial editor transport will advertise full-text synchronization. Source
replacement currently copies a flat string; advertising incremental range
updates before a bounded edit-buffer implementation would misrepresent that
cost. Reuse is currently at document/stage granularity. Imports, declaration
dependencies, and parallel query scheduling remain future work.
