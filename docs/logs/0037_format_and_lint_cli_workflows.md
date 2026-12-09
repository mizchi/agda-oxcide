# 0037: expose formatting and linting through agx

Date: 2026-12-09

Route `agx fmt`, `fmt --check`, and `lint` through the same bounded input and
diagnostic infrastructure as `check`. Formatting writes one input to stdout;
check mode permits multiple inputs and never modifies them. Lint reports ordered,
bounded diagnostics, retains dirty classification after truncation, and stops
the request on the first non-clean file. Resource failures retain status 3.

Share lexical diagnostic conversion without re-running semantic checking for
format/lint. Refusing malformed source is distinct from rejecting unsupported
semantic declarations. Process tests format a dependent identity, verify
idempotence, lint the result, and check it with the type checker. Goal diagnostics
remain visible, and formatting never supplies a proof. Full pretty-printing,
semantic lint rules, in-place writes, and language-server transport remain work.
