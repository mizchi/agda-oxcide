# Toolchain services

Services compose shared syntax and semantics into user workflows. They do not
depend on CLI argument parsing or a native backend. Product entrypoints can
reuse these in-process APIs; developer orchestration remains under `tools/`.

| Service | Behavior | Public library |
| --- | --- | --- |
| `check` | Source checking with byte-origin diagnostics | `agx-services.check` |
| `format` | Bounded trivia edits and a single forward rendering pass | `agx-services.format` |
| `lint` | Ordered style/goal diagnostics with shared formatting fixes | `agx-services.lint` |
| `prove` | Bounded introduction/assumption search with type rechecking | `agx-services.prove` |
| `workspace` | Versioned documents with shared incremental analysis queries | `agx-services.workspace` |
| `lsp` | Editor synchronization, diagnostics, formatting, symbols, and checked proof actions | `agx-services.lsp` |

Only the documented dependent-function subset currently checks. Unsupported
declarations and unresolved goals fail; upstream package compatibility is not
established by tokenization or this initial service.
