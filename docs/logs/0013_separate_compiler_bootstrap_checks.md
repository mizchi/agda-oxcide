# 0013: separate external compiler qualification from project verification

Date: 2026-12-09

The first pinned Nix developer environment implicitly ran OxCaml's entire upstream
compiler test suite. Its compiler binary was built successfully, but tens of
thousands of external test cases dominated iteration time while all current agx
native suites and eight safe specifications were already passing.

Expose `nix build .#oxcaml_checked` for the complete external compiler qualification.
Normal development builds the exact same pinned source and configure options,
without the external dependency's check phase, then runs every agx proof, native
test, dependency-policy check, fixture check, and allocation check. Do not remove
or relax any project validation. This is not a claim that the external upstream
suite passed; its initial run was still in progress when this decision was made.

Cache the Nix environment in GitHub Actions by platform and flake/lock digest.
Retain the environment through an explicit profile before garbage collection, and
allow cache writes only from pushes to main. Cache hits must never skip project
tests, proofs, or provenance checks. The initial uncached compiler bootstrap may
still be expensive; no bootstrap-time speedup measurement is claimed.

Reference: https://github.com/nix-community/cache-nix-action/tree/v7.0.2
