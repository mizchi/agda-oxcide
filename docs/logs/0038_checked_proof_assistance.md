# 0038: publish proof candidates only after ordinary type checking

Date: 2026-12-09

Extend expected-type cursors with their typed local context. Candidate checking
uses the ordinary type checker and propagates resource exhaustion. Add an
explicit elaboration callback for guided function-body goals; every proposed
term still passes the complete definition check before publication. A deliberately
invalid callback is rejected in tests.

Implement bounded function introduction and local-assumption search. Skip
anonymous/shadowed names that cannot be rendered, choose fresh binders without
capture, and render once through the owned builder. Recheck emitted identity
source through the ordinary source pipeline. Failure to find a candidate does
not establish uninhabitedness. All completed solutions publish together only
after the module checks; no source file is modified.

Expose `agx prove` with shared type-checking/search/goal limits across files. Default
search work is 4096 steps, goal count is 64, and each replacement is capped at
1 MiB. Tests cover closed identity, open goals, name capture, invalid proposals,
unsolved goals, and budget refusal. Safe candidate models remain distinct from
search/renderer/checker refinement. General application search, metas, equality
reasoning, interactive goal state, and full Agda proving remain unfinished.
