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

      # The reusable entry point. Projects pass extra packages (maven, postgres, ...) and extra
      # nixvim modules; the result shares this flake's JDK and Metals wiring.
      mkScala =
        {
          pkgs,
          extraPackages ? [ ],
          extraNvimModules ? [ ],
        }:
        let
          jdk = jdkOf pkgs;
          tools = toolsOf pkgs ++ extraPackages;
          nvim = nixvim.legacyPackages.${pkgs.stdenv.hostPlatform.system}.makeNixvimWithModule {
            inherit pkgs;
            module = {
              imports = [ ./nvim.nix ] ++ extraNvimModules;
              _module.args.scalaTools = tools;
              _module.args.jdk = jdk;
            };
          };
        in
        {
          inherit jdk tools nvim;
          devShell = pkgs.mkShell {
            packages = tools ++ [ nvim ];
            JAVA_HOME = "${jdk}";
            shellHook = ''
              echo "scala $(scala -version 2>&1 | head -1) | sbt | metals | nvim"
            '';
          };
        };
    in
    {
      lib = { inherit mkScala jdkOf; };

      packages = forAllSystems (pkgs: rec {
        nvim = (mkScala { inherit pkgs; }).nvim;
        default = nvim;
      });

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = "${(mkScala { inherit pkgs; }).nvim}/bin/nvim";
        };
      });

      devShells = forAllSystems (pkgs: {
        default = (mkScala { inherit pkgs; }).devShell;
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
