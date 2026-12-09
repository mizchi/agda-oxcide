# Proof assistance

Use bounded dependent function introduction and assumption search. Expected-type
cursors carry the type checker's typed local context; candidate checks use its ordinary
conversion rules. Completed definitions are checked again before solutions are
published. An arbitrary callback cannot install an unchecked proof.

Preserve source names for open goals, skip anonymous or shadowed assumptions that
cannot be rendered, and generate fresh lambda names without capture. Recheck a
rendered identity as source in tests. Search, goal count, type-checking work, depth, and
rendered output are bounded. No candidate found is not a proof of uninhabitedness.

Only goals at function bodies/lambda chains are currently guided. General
application search, metas, rewriting, equality reasoning, interactive goal state,
and the rest of Agda remain unfinished. The safe candidate model does not refine
the search, renderer, or executable type checker.
