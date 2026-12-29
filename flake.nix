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
      helper = settings: (nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          ./module.nix
          {
            nixpkgs.pkgs = pkgs;
            system.stateVersion = "26.05";
            services.sota-connect = settings;
          }
        ];
      }).config;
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
      nixosModules.default = ./module.nix;
      checks.${system} = {
        package = client;
        helper =
          let
            off = helper { };
            manual = helper { enable = true; };
            automatic = helper {
              enable = true;
              autoStart = true;
              users = [ "alice" ];
            };
          in
          assert !(off.systemd.services ? sota-connect || off.users.groups ? sota-connect);
          assert manual.users.groups.sota-connect.members == [ ];
          assert manual.systemd.services.sota-connect.wantedBy == [ ];
          assert automatic.users.groups.sota-connect.members == [ "alice" ];
          assert automatic.systemd.services.sota-connect.wantedBy == [ "multi-user.target" ];
          automatic.systemd.units."sota-connect.service".unit;
      };
    };
}
