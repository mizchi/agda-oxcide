# agox

An OxCaml implementation of an integrated Agda toolchain, designed around shared
in-memory infrastructure, explicit resource ownership, and independently checked
Agda specifications beside the code.

This repository is at the beginning of Phase 1. It is **not yet an Agda compiler**.
Package compatibility, self-hosting, and performance superiority have not been
established. See [the roadmap](docs/roadmap.md) for acceptance criteria and
[the decision log](docs/logs/0001-foundations.md) for the initial design.

## Development

`nix develop` supplies a pinned OxCaml compiler, Dune, Agda, and Python without
modifying the user's global toolchain. These are developer dependencies;
distributed `agox` executables must not require opam, Dune, Nix, Rust, or Agda.

All source and project documentation is written in English.
