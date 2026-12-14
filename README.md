# scala-dev

A Nix flake providing a Scala 2.13 development environment and a preconfigured Neovim
(nixvim + nvim-metals). Linux (`x86_64`, `aarch64`) and Apple Silicon macOS (`aarch64-darwin`).

Contents: JDK 21, Scala 2.13, sbt, Metals, scalafmt, scala-cli, coursier, bloop, git, ripgrep.
sbt, Scala and Metals are all built against the same JDK so they cannot disagree.

Requires [Nix](https://nixos.org/download) with flakes enabled. For the `.envrc` workflow you
also want [direnv](https://direnv.net) and [nix-direnv](https://github.com/nix-community/nix-direnv).

## Use as-is

```sh
nix run <flake-ref>              # just the editor
nix develop <flake-ref>          # shell with all tools and nvim
```

`<flake-ref>` is a path (`/path/to/scala-dev`) or a git URL (`github:<owner>/scala-dev`).
Pin a revision with `github:<owner>/scala-dev/<rev>`.

### With direnv

In your project, create `.envrc`:

```sh
use flake <flake-ref>
```

then `direnv allow`. The first load evaluates nixvim and is slow; afterwards it is cached.

## Extend it in your project

The flake exports `lib.mkScala`, which takes extra packages and extra nixvim modules and returns
`{ devShell, nvim, tools, jdk }`. It also exports `lib.jdkOf pkgs`, the shared JDK. Use it for
anything that bundles its own JDK, for example Maven.

Project `flake.nix`:

```nix
{
  inputs.scala-dev.url = "<flake-ref>";
  inputs.nixpkgs.follows = "scala-dev/nixpkgs";

  outputs =
    { scala-dev, nixpkgs, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      forAll = f: nixpkgs.lib.genAttrs systems (s: f nixpkgs.legacyPackages.${s});
    in
    {
      devShells = forAll (pkgs: {
        default =
          (scala-dev.lib.mkScala {
            inherit pkgs;
            extraPackages = [
              (pkgs.maven.override { jdk_headless = scala-dev.lib.jdkOf pkgs; })
              pkgs.postgresql
            ];
            # extraNvimModules = [ ./nvim-extra.nix ];  # more plugins, keymaps, settings
          }).devShell;
      });
    };
}
```

Project `.envrc`:

```sh
use flake
```

Commit the project's `flake.lock` to pin the toolchain per project. Extra packages are also
added to the wrapped nvim's `PATH`, so Metals and friends can find them without the dev shell.

`extraNvimModules` accepts any nixvim module, e.g.:

```nix
{ plugins.fugitive.enable = true; }
```

Nix only sees files tracked by git: `git add` new files (such as `flake.nix`) before building.

## Neovim

Leader is `<Space>`. Metals attaches automatically on `scala`, `sbt` and `java` buffers.

| Keys | Action |
| --- | --- |
| `gd` `gr` `gi` `K` | definition, references, implementation, hover |
| `<leader>rn` `<leader>ca` `<leader>cf` | rename, code action, format |
| `[d` `]d` | previous / next diagnostic |
| `<leader>mc` `<leader>mh` | Metals commands, worksheet hover |
| `<leader>ff` `fg` `fb` `fd` | telescope: files, grep, buffers, diagnostics |

## Develop this flake

```sh
nix flake check
nix fmt
```
