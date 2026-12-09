# 0036: run the upstream Agda oracle on x64

Date: 2026-12-09

Run the pinned upstream Agda smoke suite once on x64. Keep the build,
formatting, fixture, safe specification, and native test checks on both x64
and ARM64. The oracle checks upstream Agda's handling of the fixtures. This
updates the oracle runner coverage described in decision 0014.

With warm toolchain caches, CI runs 48253873255 and 48255675653 spent 124–132
seconds on the oracle on ARM64 and 38–39 seconds on x64. The full x64 job
took 70 seconds in both runs. The ARM64 job took 187–199 seconds, including
5–7 seconds for `just check`. The x64 job is expected to determine the warm
CI duration once the ARM64 oracle step is skipped. Measure the next CI run
to verify the effect.
