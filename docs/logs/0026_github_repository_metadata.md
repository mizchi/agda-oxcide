# 0026: describe the project accurately on GitHub

Date: 2026-12-09

The owner requested repository metadata configuration. Set the GitHub About
summary in English:

> Building agx: a fast, integrated Agda toolchain in OxCaml, with shared lossless
> syntax, incremental analysis, and a direct Cranelift backend.

"Building" reflects the implementation status documented in the README. It is
not a claim that Agda compilation or a Cranelift bridge is already implemented,
or that comparative performance has been established.

Set discovery topics to `agda`, `agx`, `oxcaml`, `ocaml`, `compiler`,
`dependent-types`, `type-checker`, `incremental-computation`,
`lossless-syntax-tree`, `cranelift`, `formal-verification`, and `developer-tools`.
Read the repository back through the GitHub API to verify the description and
all topics, the `main` default branch, detected MIT license, and README endpoint.
The repository identity remains `ubugeeei-prod/agda-oxcide`; the product and CLI
are named agx. No documentation website URL has been invented.
