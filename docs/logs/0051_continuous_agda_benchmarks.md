# 0051: collect continuous Agda benchmark samples

Use the prebuilt release `agx` executable to measure fresh-process checking on
the owned identity and generated 128-definition fixtures. Use the production
checking and workspace APIs to measure source stages, repeated requests, and
single-definition edits in process. Check the declaration counts, verify the
edited source identity, and record workspace recomputation counts. Keep the
existing primitive benchmarks, small source-check baseline, and allocation
profiler available independently.

Collect full samples in the existing x64 CI verification job on main and keep
the runner and fixture metadata with the raw samples. Use the current toolchain
cache and publish the summary alongside the validation evidence. Start with
observation while runner noise and reference workloads are established. Add
package-level comparisons and budgets as described in the performance plan.

The pinned upstream Agda accepts the original and edited benchmark modules.
The executable tests check the raw workspace counters. The collection command
rejects a successful process that does not report the expected Agda result.
