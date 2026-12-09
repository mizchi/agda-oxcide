# 0021: share the pinned development toolchain

Date: 2026-12-09

Adopt the `play-oxcaml` workflow for local setup, builds, tests, and formatting.
Pin OxCaml 5.4.0-ox9, Dune 3.22.2+ox, and OCamlFormat 0.29.0+ox together in a
checkout-local opam switch. The stock formatter rejects the unboxed allocation
record in `lib/allocator/allocator.ml`, and this release of the formatter fork
itself requires OxCaml. The formatter's opam libraries are development tools. The
dependency gate continues to check that project targets use only bundled Unix
and repository-owned libraries.
[play-oxcaml recipes](https://github.com/mizchi/play-oxcaml/blob/687efe34d601faabc13d638f046a8335964a6b46/justfile)

Use the existing Nix lock for Agda 2.8.0, opam, and the system build tools.
Keep the pinned upstream Nix compiler builds as separate qualification targets.
Use `tools/check.sh` to run the verifier and let it build the complete workspace
outside `dune exec`.

CI uses the same `just` recipes and caches the toolchains by runner architecture
and configuration. A cache hit still runs `just setup`, `just check`, and
`just oracle`. The Testbox workflow uses the same setup and build recipes.

Follow the project owner's current delivery policy. The contributor proposal
included one branch and pull request per feature; the owner has explicitly
authorized continued small commits and direct pushes to main in this session.

On Apple Silicon, the first `just setup` built the local switch and the second
found all three pinned packages installed. `just check` passed, including native
and allocation tests and eight safe specifications. `just oracle` accepted
the four upstream fixture entry points and rejected the owned wrong-type fixture
for the expected reason. `nix flake check --no-build --all-systems` evaluated the
three declared platforms. Linux runner execution is pending.

After the workspace split, keep the package-local verifier rules and apply
formatting to the new package Dune files. `just check` and `just oracle` passed
on the merged workspace. A temporary formatting error in the allocator package
was rejected by `just fmt-check`.
