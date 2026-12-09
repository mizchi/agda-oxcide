# 0031: retain source ownership through grammatical refinement

Date: 2026-12-09

Add immutable grammatical views over the token owner and exact token intervals.
Retain a lossless green root for the whole file. Comments, spelling, and layout
remain available to formatter/linter/editor consumers while semantic passes read
dependent function, lambda, application, universe, and goal roles directly.
There is no text dump or identifier-string copy between these passes.

Implement an initial bounded grammar for module headers and consecutive checked
signature/definition pairs. Preserve explicit/implicit binders and source-level
goals. Accept only supported safe options; reject imports, unsupported declarations,
and checking-policy changes explicitly. Node and recursive depth limits prevent
unbounded parse structures. Top-level layout is supported, not full Agda layout.

The safe model proves that role refinement preserves an origin. Tests cover
reconstruction, view ownership, binding roles, declaration boundaries, unsupported
features, goals, and bounds. Neither model nor tests establish complete parser
refinement or Agda compatibility. Literal interpretation, full layout/mixfix,
imports, data, and records remain separate implementation work.
