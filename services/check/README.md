# Source checking

Compose the lossless lexer, source-owned surface views, canonical resolution,
expected-type-guided elaboration, and independent type checking in memory.
Successful reports retain syntax and checked semantics. Failures retain byte
origins and distinguish lexical, surface, typing, and resource errors.

The owned identity fixture is exercised through this path without invoking Agda.
Imports and other unsupported declarations fail explicitly. Unsolved goals never
become successful modules. Type-checking fuel can be carried across successful
requests by a workspace caller. Source bytes and semantic work have separate limits.

The safe outcome model distinguishes checked results from failures. It is not a
refinement of the source pipeline or a proof of full Agda compatibility.
