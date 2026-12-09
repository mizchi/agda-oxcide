# Lossless surface views

Keep grammatical roles linked to their token owner and exact token intervals.
The file retains the entire lossless green tree, including trivia and malformed
source diagnostics. Type checking, formatting, linting, and editor queries can
read the same syntax rather than exchanging copied identifier strings or a text
dump. Surface views are immutable and cannot be constructed by clients.

This first grammar supports module headers, consecutive signature/definition
pairs, dependent explicit/implicit function types, application, lambdas, grouped
expressions, universe subscripts, and visible goals. Top-level indentation ends
declarations; this is not complete Agda layout or mixfix support. Imports, data,
records, unsupported pragmas/options, and other unsupported declarations fail
explicitly. Goals remain syntax views and must be rejected by checking services.

Node count and recursive parse depth are bounded. The safe model establishes
origin preservation when refining a grammatical role, not parser refinement or
complete language compatibility.
