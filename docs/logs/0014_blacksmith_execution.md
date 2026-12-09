# 0014: use Blacksmith for CI and performance infrastructure

Date: 2026-12-09

The owner explicitly authorized full use of Blacksmith, including CI, benchmarks,
and Testboxes. The organization's Blacksmith GitHub App installation covers all
repositories, as verified through GitHub's installations API.

Use a 2-vCPU Ubuntu 24.04 runner for checkout/manifest checks, a 32-vCPU x64
runner for native verification, and a 16-vCPU ARM64 runner for cross-architecture
verification. Keep the compiler, OS version, and source/fixture revisions pinned.
The same proofs, native tests, allocation tests, and upstream oracle smoke suite
must pass on both architectures; a faster runner never relaxes acceptance.

Use platform-specific Nix caches. Before making performance claims, record actual
CPU/memory/cgroup characteristics rather than inferring capacity from the label.
Benchmarks must preserve raw samples, checksums, repetitions, execution order,
compiler/source revisions, and cold/warm definitions, including slower results.

Testboxes can run local changes in hydrated CI environments and should be reused
within a task, then stopped. They require separate Blacksmith authentication;
GitHub CLI authentication alone is not evidence of a usable Testbox credential.
Installing or configuring a CLI is not evidence that remote tests ran. The CLI
is a developer utility and must never become an agx runtime dependency.

The owner subsequently clarified that larger runners are free for this project
and explicitly encouraged sizing up when it saves time. Keep heavy verification
on 32-vCPU x64 / 16-vCPU ARM64 and adjust from measurements. Add the pinned
begin/run Testbox workflow, authenticated usage instructions, and raw environment/
verification artifact retention. The CLI reports no authenticated organization;
actual session execution remains distinct from workflow hydration validation.

References:
- https://docs.blacksmith.sh/blacksmith-runners/overview
- https://docs.blacksmith.sh/blacksmith-testbox/overview.md
- https://docs.blacksmith.sh/blacksmith-cli/testbox.md
