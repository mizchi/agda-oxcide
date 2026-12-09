{
  description = "agx: an OxCaml toolchain for Agda";

  inputs.oxcaml.url = "github:oxcaml/oxcaml/5b5f19c242ee617ba50e88a43d89fb45afb744bd";
  inputs.nixpkgs.follows = "oxcaml/nixpkgs";

  outputs = { self, nixpkgs, oxcaml }:
    let
      systems = [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ];
      forSystems = nixpkgs.lib.genAttrs systems;
    in {
      devShells = forSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          compiler = oxcaml.packages.${system}.oxcaml.override {
            withMerlin = false;
            withAstDependentLibs = false;
            withJsoo = false;
          };
        in {
          default = pkgs.mkShell {
            packages = [ compiler pkgs.ocamlPackages.dune_3 pkgs.agda pkgs.jq pkgs.coreutils ];
          };
        });
    };
}
