# Remote validation and measurement

CI runs native verification on Blacksmith x64 32-vCPU and ARM64 16-vCPU runners.
The small checkout job uses 2 vCPU. Choose runner sizes by measured elapsed time
and useful parallelism; do not restrict builds or benchmarks to the smallest tier.
Actual environment data and full verification/oracle logs are retained as workflow
artifacts for 30 days. Runner labels alone are not hardware measurements.

## Testboxes

`.github/workflows/testbox.yml` hydrates the pinned environment and compiles the
tools on a 32-vCPU runner. It supports Blacksmith's begin/run protocol and an
empty-ID hydration-validation mode. The workflow itself does not run the suite;
the warm box is intended for repeated commands against local changes.

With a separately authenticated Blacksmith CLI:

```sh
blacksmith testbox warmup testbox.yml --job testbox --idle-timeout 10
blacksmith testbox run --id <returned-id> "nix develop --command dune exec tools/check.exe -- all"
blacksmith testbox run --id <returned-id> "nix develop --command dune exec tools/check.exe -- oracle"
blacksmith testbox stop --id <returned-id>
```

Reuse a session within a task and stop it when finished. Use an organization token
for shared machine agents through Blacksmith's supported authentication flow.
Never put credentials in this repository or reports. The local CLI was installed
under ignored `.tools/bin/` with automatic updates disabled; no Blacksmith
organization authentication was present when this integration was prepared.
Hydration validation is not evidence that an authenticated Testbox session ran.

## Benchmarks

The current native suite measures allocation of small infrastructure primitives.
It does not benchmark Agda checking or native program execution, which are not
implemented. Before extending it into timing comparisons, retain full base/head
SHAs, compiler and fixture revisions, CPU/memory/cgroup data, flags, warmup rules,
raw repetitions, checksums, failures, and paired execution order. Keep cold builds,
warm builds, no-op edits, and semantic edits separate. Preserve slower samples and
report limitations; do not infer a speedup from a runner upgrade or one timing.

Blacksmith is development infrastructure, not a dependency of agx executables.
