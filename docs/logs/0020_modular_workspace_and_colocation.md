# 0020: make libraries explicit workspace packages and colocate their unit tests

Date: 2026-12-09

The owner requested an obvious library layer, a modular monorepo workspace, and
colocated tests where practical. Move existing infrastructure to `lib/`, give each
library its own Dune project/package and explicit dependency edges, and connect
them through the root workspace. Remove the unqualified all-in-one source library
rather than retaining a duplicate umbrella API before any public release.

Keep each implementation, interface, Agda specification, and unit test together.
Only cross-library tests and the external compatibility corpus remain under
`tests/`. Install the specification alongside each library's source and retain
the root MIT license in package installation metadata. The development verifier
discovers implementation/specification/test associations from these colocated
paths and continues to reject third-party OCaml dependencies.

Use public package library names consistently in dependencies, including unit
tests. Dune's dependency report can classify private aliases as external even
when the build resolves them locally. The verifier permits exact public names
declared by workspace libraries, not a blanket `agx-*` prefix, and its metadata
reader accepts ordinary Dune line comments.

The following slice will improve test expression with named behavioral cases and
shared dependency-free assertions. Relocation alone is not the requested
readability improvement, and does not complete the language toolchain.
