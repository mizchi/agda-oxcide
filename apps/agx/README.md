# agx entrypoint

Run `agx check FILE...` to check the implemented dependent-function subset in
process. Use `-` for standard input. Unsupported syntax, unknown names, and goals
fail explicitly. This is not yet a full Agda compiler or package checker.

Input uses a reusable byte buffer and the owned builder without a temporary
string per read. Defaults bound each file to 16 MiB, aggregate source to 64 MiB,
file count to 1024, and shared kernel work to one million steps. Reading verifies
EOF even at the exact byte limit. Diagnostics retain byte origins and print
bounded single-line messages. No developer executable is invoked by agx.

Exit statuses are 0 success, 1 rejected source, 2 invalid usage, 3 exhausted
resource budget, 4 I/O failure, and 70 internal failure. The safe model records
that protocol; it does not refine OS input or the entire executable.
