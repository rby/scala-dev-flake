{
  description = "Scala 2.13 development environment with a standalone nixvim (Linux + nix-darwin)";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, nixvim, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      # One JDK shared by sbt, scala, and Metals so they never disagree.
      jdkOf = pkgs: pkgs.jdk21;
      toolsOf =
        pkgs:
        let
          jdk = jdkOf pkgs;
        in
        [
          jdk
          (pkgs.scala_2_13.override { jre = jdk; })
          (pkgs.sbt.override { jre = jdk; })
          (pkgs.metals.override { jre = jdk; })
          pkgs.scalafmt
          pkgs.scala-cli
          pkgs.coursier
          pkgs.bloop
          pkgs.git
          pkgs.ripgrep
        ];

      nvimOf =
        pkgs:
        nixvim.legacyPackages.${pkgs.stdenv.hostPlatform.system}.makeNixvimWithModule {
          inherit pkgs;
          module = {
            imports = [ ./nvim.nix ];
            _module.args.scalaTools = toolsOf pkgs;
            _module.args.jdk = jdkOf pkgs;
          };
        };
    in
    {
      packages = forAllSystems (pkgs: rec {
        nvim = nvimOf pkgs;
        default = nvim;
      });

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = "${nvimOf pkgs}/bin/nvim";
        };
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = toolsOf pkgs ++ [ (nvimOf pkgs) ];
          JAVA_HOME = "${jdkOf pkgs}";
          shellHook = ''
            echo "scala $(scala -version 2>&1 | head -1) | sbt | metals | nvim"
          '';
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
