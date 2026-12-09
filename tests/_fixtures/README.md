# Compatibility corpus

`git/` contains pinned, locally editable upstream repositories. Gitlinks preserve
the exact revisions; their licenses and per-file notices remain in those
repositories. They are test inputs, not production dependencies. Initialize with
`git submodule update --init --recursive`. Never update to a floating branch as
part of a normal test run.

`owned/` contains original agx test cases. A valid case and an invalid case are
different outcomes: a negative test passes only if its expected diagnostic is
produced. An infrastructure error is never an expected rejection.

The initial corpus includes Agda's standard library and Cubical library, pinned
to releases documented for the same upstream Agda 2.8.0 oracle. Full compatibility
is the objective; a small oracle smoke suite does not establish that objective.
agx must report unsupported stages as incomplete rather than pass these packages
by invoking upstream Agda.
