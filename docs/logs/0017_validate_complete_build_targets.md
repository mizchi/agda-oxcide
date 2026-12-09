# 0017: attach the core library to its package and validate complete builds

Date: 2026-12-09

The first remote Testbox hydration validation failed at `dune build @all`: the
declared `agx` package had no attached public stanzas. Module-focused `runtest`
did not traverse the package installation target, so it had not exposed the error.

Give the shared library the public name `agx.core`, associating it with package
`agx`. This makes the infrastructure a real build/install target instead of
allowing an empty package to conceal the problem. It does not introduce an opam
dependency or imply that the Agda compiler or agx CLI is implemented.

Require a complete `dune build @all` before native test execution as well as during
hydration, so CI checks packaging targets too. Re-run the Testbox workflow in its
empty-ID validation mode after the fix. That run validates setup/build targets;
authenticated interactive Testbox execution is still a separate operation.
