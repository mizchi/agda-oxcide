# Publish checked, versioned proof edits

The language server now uses the workspace's proof query for quick fixes. The
client must advertise both code-action literals and versioned document edits.
Without both, the server omits the capability and does not offer an unsafe
unversioned fallback.

Return one document edit containing every checked goal replacement, tagged with
the exact current document version. Proving checks the whole module before
publishing candidates; a partial selection must not discard the other edits on
which that acceptance depended. The requested range must intersect a goal and
the requested action kinds must permit a quick fix. No edits are applied by the
server. The client's version check protects against applying an old proposal.

The source-stage and proof results are reused across identical-content updates;
only the edit's transport version changes. Replacement output has an additional
aggregate 1 MiB quota. Tests apply returned UTF-16 edits back to source and check
the result through the ordinary source API. They also cover capability refusal,
range endpoints, kind filtering, an unprovable type, and reuse counters.

The colocated safe model adds stale/current edit laws. It remains an abstract
model, not a native implementation or client-behavior refinement. References:
[code actions](https://raw.githubusercontent.com/microsoft/language-server-protocol/gh-pages/_specifications/lsp/3.17/language/codeAction.md)
and [versioned workspace edits](https://raw.githubusercontent.com/microsoft/language-server-protocol/gh-pages/_specifications/lsp/3.17/types/workspaceEdit.md).
