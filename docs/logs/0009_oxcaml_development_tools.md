# 0009: move developer orchestration to tools and remove Python

Date: 2026-12-09

The owner requested that developer scripts also stop using Python and live under
`tools/`. Replace the temporary Python verifier with an OxCaml executable. Keep
subprocess arguments structured, preserve complete command logs under ignored
`.tools/check_logs/`, and return failure for invalid inputs or infrastructure errors.
The small shell smoke test checks help, invalid command handling, and missing
oracle handling. Its colocated Agda model proves fail-closed aggregation, not
correctness of external tools or OS process execution.

`jq` reads the declarative fixture manifest and `sha256sum` verifies notice
digests in the developer environment. They are not agx runtime dependencies.
The normal compiler path remains in-memory and does not use these developer-only
subprocesses. CI and README commands now invoke the OxCaml verifier.
