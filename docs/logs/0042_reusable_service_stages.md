# Reusable service stages

Checking now exposes bounded scanning, surface parsing, and checking of an
existing surface view. Proof search likewise accepts that view. The ordinary
source APIs compose the same stages rather than keeping a separate path.

This permits persistent editor queries to share token storage and surface
ownership across checking, proving, formatting, and linting. Passing a view to
checking does not bypass lexical validation or kernel validation. Unit tests
assert physical identity of the retained surface and token owners and check
proof search through the same API.
