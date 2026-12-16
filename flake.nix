{
  description = "Scala (2.13 or 3) development environment with a standalone nixvim and IntelliJ (Linux + nix-darwin)";

  # nixvim and the neovim build are cached here; without it neovim 0.13 compiles locally.
  nixConfig = {
    extra-substituters = [ "https://nix-community.cachix.org" ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Neovim 0.13.0 for nixvim (not yet in nixpkgs); the overlay builds neovim-src.
    neovim-nightly-overlay = {
      url = "github:nix-community/neovim-nightly-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.neovim-src.url = "github:neovim/neovim/v0.13.0";
    };
  };

  outputs =
    {
      nixpkgs,
      nixvim,
      neovim-nightly-overlay,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      scalaVersions = [
        "2.13"
        "3"
      ];

      # One JDK shared by sbt, scala, Metals and friends so they never disagree.
      jdkOf = pkgs: pkgs.jdk21;

      scalaOf =
        pkgs: version:
        let
          jre = jdkOf pkgs;
        in
        {
          "2.13" = pkgs.scala_2_13.override { inherit jre; };
          "3" = pkgs.scala_3.override { inherit jre; };
        }
        .${version};

      toolsOf =
        pkgs: version:
        let
          jdk = jdkOf pkgs;
        in
        [
          jdk
          (scalaOf pkgs version)
          (pkgs.sbt.override { jre = jdk; })
          (pkgs.mill.override { jre = jdk; })
          (pkgs.metals.override { jre = jdk; })
          (pkgs.scalafmt.override { jre = jdk; })
          (pkgs.scalafix.override { jre8 = jdk; })
          (pkgs.scala-cli.override { jre = jdk; })
          (pkgs.coursier.override { jre = jdk; })
          (pkgs.giter8.override { jre = jdk; })
          (pkgs.bloop.override { jre = jdk; })
          pkgs.git
          pkgs.lazygit
          pkgs.ripgrep
          pkgs.fd
        ];

      # IntelliJ IDEA with the Scala plugin. nixpkgs' open-source build is unmaintained and flagged
      # vulnerable, so this is the unified `intellij-idea` (free tier, unfree licence), imported with
      # a narrow unfree allowance so callers' `pkgs` need not allow unfree globally.
      # The plugin build must match the IDE build (2026.2 / 262.*); bump both together.
      ideaOf =
        pkgs: jdk: tools:
        let
          idePkgs = import pkgs.path {
            inherit (pkgs.stdenv.hostPlatform) system;
            config.allowUnfreePredicate =
              pkg:
              builtins.elem (nixpkgs.lib.getName pkg) [
                "intellij-idea"
                "intellij-idea-with-plugins"
                "idea-with-plugins"
              ];
          };
          scalaPlugin = idePkgs.fetchzip {
            url = "https://plugins.jetbrains.com/files/1347/1203288/scala-intellij-bin-2026.2.21.zip";
            hash = "sha256-BtkqI5woOxguLz+XjpJZ52K2opJmbqTpuUEFl2mnprw=";
          };
          vmoptions = pkgs.writeText "idea.vmoptions" ''
            -Xms512m
            -Xmx4g
            -XX:ReservedCodeCacheSize=512m
            -Dsun.java2d.uiScale.enabled=true
          '';
          withPlugins = idePkgs.jetbrains.plugins.addPlugins idePkgs.intellij-idea [ scalaPlugin ];
        in
        pkgs.symlinkJoin {
          name = "idea-scala";
          paths = [ withPlugins ];
          nativeBuildInputs = [ pkgs.makeWrapper ];
          # The IDE itself runs on its bundled JBR; JAVA_HOME and PATH steer the *project* tooling
          # (sbt import, scalafmt, scalafix) to the same toolchain as the shell and Metals.
          postBuild = ''
            wrapProgram $out/bin/${withPlugins.meta.mainProgram} \
              --set JAVA_HOME ${jdk} \
              --set IDEA_VM_OPTIONS ${vmoptions} \
              --prefix PATH : ${nixpkgs.lib.makeBinPath tools}
          '';
          meta.mainProgram = withPlugins.meta.mainProgram;
        };

      # The reusable entry point. Projects pass the Scala line, extra packages (maven, postgres,
      # ...) and extra nixvim modules; the result shares this flake's JDK and Metals wiring.
      mkScala =
        {
          pkgs,
          scala ? "2.13",
          extraPackages ? [ ],
          extraNvimModules ? [ ],
          # Put IntelliJ on the dev shell's PATH. Off by default: it is a ~1 GB download.
          withIdea ? false,
        }:
        assert nixpkgs.lib.assertOneOf "scala" scala scalaVersions;
        let
          jdk = jdkOf pkgs;
          tools = toolsOf pkgs scala ++ extraPackages;
          system = pkgs.stdenv.hostPlatform.system;
          nvim = nixvim.legacyPackages.${system}.makeNixvimWithModule {
            inherit pkgs;
            module = {
              imports = [ ./nvim.nix ] ++ extraNvimModules;
              _module.args.scalaTools = tools;
              _module.args.jdk = jdk;
              _module.args.neovim = neovim-nightly-overlay.packages.${system}.default;
            };
          };
          idea = ideaOf pkgs jdk tools;
          loginShellCmd =
            if pkgs.stdenv.hostPlatform.isDarwin then
              "dscl . -read /Users/$(id -un) UserShell | awk '{print $2}'"
            else
              "getent passwd \"$(id -un)\" | cut -d: -f7";
        in
        {
          inherit
            jdk
            tools
            nvim
            idea
            ;
          devShell = pkgs.mkShell {
            packages = tools ++ [ nvim ] ++ nixpkgs.lib.optional withIdea idea;
            JAVA_HOME = "${jdk}";
            shellHook = ''
              # `nix develop` always starts bash. Hand an interactive session over to the user's
              # own shell, keeping this environment (it is all exported). direnv and
              # `nix develop -c` are non-interactive, so they never reach this.
              if [[ $- == *i* && -z "''${SCALA_DEV_HANDOFF:-}" ]]; then
                # $SHELL is clobbered by the stdenv (it is bash here), so ask the account database.
                user_shell="$(${loginShellCmd})"
                if [[ -x "$user_shell" ]]; then
                  export SCALA_DEV_HANDOFF=1 SHELL="$user_shell"
                  exec "$user_shell"
                fi
              fi
              echo "scala $(scala -version 2>&1 | head -1) | sbt | metals | nvim"
            '';
          };
        };
    in
    {
      lib = { inherit mkScala jdkOf scalaVersions; };

      packages = forAllSystems (
        pkgs:
        let
          s = mkScala { inherit pkgs; };
        in
        {
          nvim = s.nvim;
          idea = s.idea;
          default = s.nvim;
        }
      );

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = "${(mkScala { inherit pkgs; }).nvim}/bin/nvim";
        };
        idea = {
          type = "app";
          program = nixpkgs.lib.getExe (mkScala { inherit pkgs; }).idea;
        };
      });

      # `nix develop` = 2.13; `nix develop .#scala3` for Scala 3.
      devShells = forAllSystems (pkgs: {
        default = (mkScala { inherit pkgs; }).devShell;
        scala213 = (mkScala { inherit pkgs; }).devShell;
        scala3 =
          (mkScala {
            inherit pkgs;
            scala = "3";
          }).devShell;
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
