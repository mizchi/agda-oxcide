{
  description = "agx: an OxCaml toolchain for Agda";

  inputs.oxcaml.url = "github:oxcaml/oxcaml/5b5f19c242ee617ba50e88a43d89fb45afb744bd";
  inputs.nixpkgs.follows = "oxcaml/nixpkgs";

  outputs = { nixpkgs, oxcaml, ... }:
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
        # Keep an explicit upstream compiler build with and without its suite.
        oxcaml = (checkedCompiler system).overrideAttrs (_: { doCheck = false; });
      });
      devShells = forSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in {
          default = pkgs.mkShell {
            AGX_DEV_SHELL = "1";
            packages = with pkgs; [
              agda autoconf automake coreutils jq just opam pkg-config rsync which
            ];
          };
        });
    };
}
