# Shared semantic infrastructure

Own resolution, elaboration, checking, checked terms, and semantic queries here.
Checking and proof assistance use the same type checker. Formatting and linting
may query semantic information without depending on native compilation. Language
server requests retain the same source origins and snapshot ownership as other
services. Native lowering consumes checked terms after these stages succeed.

| Component | Responsibility | Public library |
| --- | --- | --- |
| `typing` | Bounded dependent Pi/lambda checking and semantic conversion | `agx-semantics.typing` |
| `elaborator` | Canonical resolution and expected-type-guided lambda insertion | `agx-semantics.elaborator` |

Keep specifications and tests beside each implementation. A checked mathematical
model does not establish executable refinement; document the current proof
boundary and unsupported language features explicitly.
