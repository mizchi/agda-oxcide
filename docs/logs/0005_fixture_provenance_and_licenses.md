# 0005: pin a version-compatible corpus and retain license boundaries

Date: 2026-12-09

The owner emphasized license care. Keep upstream test inputs as pinned gitlinks,
retain their notices, and keep them separate from original production code.
Do not copy Agda's implementation into this project. Inventory file-level
exceptions and exact notice digests rather than relying on repository metadata.

Pin standard-library v2.4 and cubical v0.9 for an Agda 2.8.0 oracle baseline.
An initial checkout used standard-library v2.4.1, whose release commit explicitly
targets Agda 2.9; correct that mismatch before defining the oracle suite.
Cubical v0.9 documents Agda 2.8.0 support. These pins are inputs, not evidence of
agx compatibility. Full-corpus checking remains a Phase 1 completion gate.

GitHub HTTPS URLs were rewritten to SSH by the machine's Git configuration, and
SSH authentication was unavailable. Use per-command, repository-scoped HTTPS
overrides with the existing authenticated credential helper. Do not change global
Git configuration or expose credentials.

The project license is awaiting the owner's selection. No license is silently
chosen on their behalf. Native release notices and transitive backend licensing
remain explicit delivery requirements.
