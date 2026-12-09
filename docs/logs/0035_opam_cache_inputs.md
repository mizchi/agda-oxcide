# 0035: scope opam cache keys to toolchain setup

The opam cache stores the compiler, Dune, and OCamlFormat together with their
switch metadata. Keep their version pins and installation commands in
`tools/setup_switch.sh`. CI and Testbox hash that script and the Nix flake and
lockfile, with runner OS and architecture in the key. The flake inputs cover the
compiler's native build environment, since the switch can refer to Nix store
paths. `just setup` delegates to the same script locally and on runners.

Adding the benchmark recipes changed `justfile` and invalidated the old opam key
while the installed versions stayed fixed. The [cold run][cold] spent 21m55s on
ARM64 cache restoration and setup. A later [run][warm] with the same toolchain
inputs restored both archives and completed those steps in 40s. The new key
requires one cold fill per runner platform. Later edits to unrelated recipes
leave the key reusable.

Locally, CI and Testbox produced the same key inputs. Adding an unrelated recipe
left their digest stable, and changing the compiler pin changed it. A mock opam
call trace covered switch creation and reuse. `just setup` reused the installed
pins, and `just check` passed.

[cold]: https://github.com/ubugeeei-prod/agda-oxcide/actions/runs/48248406847
[warm]: https://github.com/ubugeeei-prod/agda-oxcide/actions/runs/48252442490
