{
  description = "Ardia browser for NixOS, updated automatically from signed upstream releases";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      # sources.json only tracks upstream's x86-64 build.
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      packages.${system} = {
        ardia = pkgs.callPackage ./package.nix { };
        default = self.packages.${system}.ardia;
      };

      overlays.default = final: _prev: {
        ardia = final.callPackage ./package.nix { };
      };

      checks.${system}.ardia = self.packages.${system}.ardia;

      formatter.${system} = pkgs.nixfmt;
    };
}
