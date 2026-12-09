# Name dependent checking by responsibility

The dependent type checker lives in `semantics/typing/`, exports `Typing`, and
installs as `agx-semantics.typing`. Implementation, interface, tests, and safe
specification share the `typing` basename. Elaboration exposes its checked state
through `Elaborator.typing`; checking and proof assistance consume the same API.

Use concrete responsibility names throughout the workspace. Update callers,
package declarations, diagnostics, documentation, and older document paths
together, so the repository has one current vocabulary. This is a naming change;
the term representation, conversion algorithm, quotas, and checking behavior
remain covered by the existing tests and colocated specification.
