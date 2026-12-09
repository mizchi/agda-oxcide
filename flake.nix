{
  description = "agx: an OxCaml toolchain for Agda";

  inputs.oxcaml.url = "github:oxcaml/oxcaml/5b5f19c242ee617ba50e88a43d89fb45afb744bd";
  inputs.nixpkgs.follows = "oxcaml/nixpkgs";

  outputs = { self, nixpkgs, oxcaml }:
    let
      systems = [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ];
      forSystems = nixpkgs.lib.genAttrs systems;
      checkedCompiler = system: oxcaml.packages.${system}.oxcaml.override {
        withMerlin = false;
        withAstDependentLibs = false;
        withJsoo = false;
      };
    in {
      packages = forSystems (system: {
        oxcaml_checked = checkedCompiler system;
        # The external compiler's entire upstream suite is an explicit target.
        # Every agx proof, native test, and allocation check still runs in CI.
        oxcaml = (checkedCompiler system).overrideAttrs (_: { doCheck = false; });
      });
      devShells = forSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          compiler = self.packages.${system}.oxcaml;
        in {
          default = pkgs.mkShell {
            packages = [ compiler pkgs.ocamlPackages.dune_3 pkgs.agda pkgs.jq pkgs.coreutils ];
          };
        });
    };
}
