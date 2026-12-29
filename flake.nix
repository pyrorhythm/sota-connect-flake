{
  description = "Sota Connect for Linux ARM64";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/23bf3288d87fd6d46b0f2ef6e7050b770839f5d6";

  outputs = { nixpkgs, ... }:
    let
      system = "aarch64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "sota-connect";
      };
      client = pkgs.callPackage ./package.nix { };
    in
    {
      packages.${system} = {
        default = client;
        sota-connect = client;
      };
      apps.${system}.default = {
        type = "app";
        program = nixpkgs.lib.getExe client;
        meta.description = client.meta.description;
      };
      checks.${system}.package = client;
    };
}
