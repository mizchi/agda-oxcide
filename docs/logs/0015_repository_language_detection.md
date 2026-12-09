# 0015: classify OxCaml sources explicitly without hiding infrastructure

Date: 2026-12-09

The owner observed a 100% Nix language bar. GitHub's languages API still returned
only `Nix: 814` while the latest main tree already contained 73,592 bytes of tracked
`.ml`, `.mli`, and `.agda` files. The repository metadata also still reported size
zero. These statistics did not represent the current source tree.

GitHub Linguist currently recognizes OCaml and Agda, with no distinct OxCaml
language entry. Declare `.ml`/`.mli` as OCaml and `.agda` as Agda in `.gitattributes`;
mark upstream compatibility inputs as vendored. Keep Nix detectable rather than
hiding real infrastructure to manufacture a language percentage. Display and API
statistics update asynchronously after default-branch pushes; verify the published
result separately from the committed attributes.

References:
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-repository-languages
- https://github.com/github-linguist/linguist/blob/main/docs/overrides.md
