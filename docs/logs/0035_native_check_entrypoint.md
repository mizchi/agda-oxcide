# 0035: run source checking through the native agx entrypoint

Date: 2026-12-09

Add the native `agx check` executable under `apps/agx`, consuming the same source
checking service as other product integrations. It invokes no developer program
or upstream Agda. A process test clears PATH and still checks the owned identity
fixture. This is a dependent-function preview, not complete Agda support.

Read source through a reusable byte buffer and the owned builder. Add a byte-slice
append API that copies directly from that buffer; later input mutation cannot
alter published builder contents. Check exact EOF at the byte limit. Default
budgets cap each file at 16 MiB, aggregate input at 64 MiB, file count at 1024,
and shared type-checking fuel at one million steps. Carry remaining fuel across
successful files and stop on the first failure. Bound diagnostic display text.

Expose statuses 0 success, 1 rejected source, 2 invalid usage, 3 exhausted budget,
4 I/O failure, and 70 internal failure. Test actual files and stdin, malformed
encoding, type mismatch, goals, exact/overflow input limits, missing files, and
usage. The colocated safe model states the status protocol; it does not refine
OS I/O, cancellation, or the full executable. Package distribution, complete
workspace imports, other workflows, and the native backend remain unfinished.
