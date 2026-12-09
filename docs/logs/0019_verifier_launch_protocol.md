# 0019: avoid recursively building the running verifier through dune exec

Date: 2026-12-09

After expanding native checks to `dune build @all`, invoking the verifier through
`dune exec` could leave the nested full-workspace build waiting indefinitely.
The same native verification completed when launched as a standalone executable.

Add a small POSIX launcher under `tools/` that builds the verifier first, then
executes it directly. The verifier remains OxCaml and has no third-party OCaml
dependencies. Update current development, remote, and CI commands to use the
launcher. Keep complete package builds in verification; do not avoid the package
target that exposed the earlier hydration defect.
