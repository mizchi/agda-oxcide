# Named behavioral tests

Keep unit tests beside the implementation and specification. Give each behavior a
small named function, create fresh state within the case, and list cases at the end
of the file. Use explicit expected values and narrow exception expectations. Keep
large boundary matrices inside a clearly named property case; do not replace them
with a handful of examples during cleanup.

The runner adds the suite and case name to failures while preserving the original
backtrace. Unexpected infrastructure errors fail the suite. The safe Agda model
proves fail-closed outcome aggregation; it does not refine OS output or runtime
exception machinery. This package is test infrastructure, not a production runtime
dependency.
