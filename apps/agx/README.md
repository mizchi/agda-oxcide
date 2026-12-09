# agx entrypoint

Run `agx check FILE...` to check the implemented dependent-function subset in
process. Use `-` for standard input. Unsupported syntax, unknown names, and goals
fail explicitly. This is not yet a full Agda compiler or package checker.

Input uses a reusable byte buffer and the owned builder without a temporary
string per read. Defaults bound each file to 16 MiB, aggregate source to 64 MiB,
file count to 1024, and shared type-checking work to one million steps. Reading verifies
EOF even at the exact byte limit. Diagnostics retain byte origins and print
bounded single-line messages. No developer executable is invoked by agx.

`agx fmt FILE` writes the initial formatter's output to stdout. `agx fmt --check
FILE...` checks without modifying input. `agx lint FILE...` reports style issues
and visible goals using the same token origins and formatting fixes. These are
initial rule sets, not a complete pretty-printer or semantic linter.

`agx prove FILE...` searches function-body goals using function introduction and
local assumptions. It prints complete candidate source only after the module
checks with those candidates installed. It never modifies the input. Search and
goal budgets are shared across files; `--max-search` controls search work. This
is not yet general application, equality, or metavariable proof search.

`agx lsp` serves the initial language server over framed standard input/output.
It shares cached analysis across diagnostics, formatting, and document symbols.
See [the service](../../services/lsp/README.md) for capabilities and bounds.

Exit statuses are 0 success, 1 rejected source or tooling diagnostics, 2 invalid usage or framing, 3 exhausted
resource budget, 4 I/O failure, and 70 internal failure. The safe model records
that protocol; it does not refine OS input or the entire executable.
