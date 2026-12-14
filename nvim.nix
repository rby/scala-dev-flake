{
  pkgs,
  scalaTools,
  jdk,
  ...
}:
{
  # Tools Metals/sbt need are put on the wrapped nvim's PATH, so `nix run` works anywhere.
  extraPackages = scalaTools;

  globals = {
    mapleader = " ";
    maplocalleader = " ";
  };

  opts = {
    number = true;
    relativenumber = true;
    expandtab = true;
    shiftwidth = 2;
    tabstop = 2;
    signcolumn = "yes";
    termguicolors = true;
    updatetime = 300;
    # Metals status in the cmdline area; recommended by nvim-metals.
    shortmess.__raw = ''vim.o.shortmess .. "c"'';
  };

  colorschemes.catppuccin.enable = true;

  plugins = {
    web-devicons.enable = true;
    lualine.enable = true;
    gitsigns.enable = true;
    which-key.enable = true;
    treesitter = {
      enable = true;
      settings.highlight.enable = true;
      grammarPackages = with pkgs.vimPlugins.nvim-treesitter.builtGrammars; [
        scala
        java
        nix
        lua
        json
        yaml
        markdown
      ];
    };
    telescope = {
      enable = true;
      keymaps = {
        "<leader>ff" = "find_files";
        "<leader>fg" = "live_grep";
        "<leader>fb" = "buffers";
        "<leader>fd" = "diagnostics";
      };
    };
    lsp-format.enable = false;
    cmp = {
      enable = true;
      autoEnableSources = true;
      settings = {
        sources = [
          { name = "nvim_lsp"; }
          { name = "path"; }
          { name = "buffer"; }
        ];
        mapping = {
          "<C-Space>" = "cmp.mapping.complete()";
          "<CR>" = "cmp.mapping.confirm({ select = true })";
          "<Tab>" = "cmp.mapping.select_next_item()";
          "<S-Tab>" = "cmp.mapping.select_prev_item()";
        };
      };
    };
    dap.enable = true;
    dap-ui.enable = true;
  };

  # nixvim has no metals module: wire nvim-metals directly. It attaches Metals on scala/sbt/java
  # buffers and adds build import, compile, worksheets and DAP on top of plain LSP.
  extraPlugins = [
    pkgs.vimPlugins.nvim-metals
    pkgs.vimPlugins.plenary-nvim
  ];
  extraConfigLua = ''
    local metals = require("metals")
    local config = metals.bare_config()
    config.settings = {
      metalsBinaryPath = "${pkgs.metals}/bin/metals",
      javaHome = "${jdk}",
      showImplicitArguments = true,
      showInferredType = true,
    }
    config.init_options.statusBarProvider = "on"
    config.capabilities = require("cmp_nvim_lsp").default_capabilities()
    config.on_attach = function(_, _) metals.setup_dap() end
    local group = vim.api.nvim_create_augroup("nvim-metals", { clear = true })
    vim.api.nvim_create_autocmd("FileType", {
      pattern = { "scala", "sbt", "java" },
      callback = function() metals.initialize_or_attach(config) end,
      group = group,
    })
  '';

  keymaps = [
    {
      mode = "n";
      key = "gd";
      action.__raw = "vim.lsp.buf.definition";
    }
    {
      mode = "n";
      key = "gr";
      action.__raw = "vim.lsp.buf.references";
    }
    {
      mode = "n";
      key = "gi";
      action.__raw = "vim.lsp.buf.implementation";
    }
    {
      mode = "n";
      key = "K";
      action.__raw = "vim.lsp.buf.hover";
    }
    {
      mode = "n";
      key = "<leader>rn";
      action.__raw = "vim.lsp.buf.rename";
    }
    {
      mode = "n";
      key = "<leader>ca";
      action.__raw = "vim.lsp.buf.code_action";
    }
    {
      mode = "n";
      key = "<leader>cf";
      action.__raw = "function() vim.lsp.buf.format({ async = true }) end";
    }
    {
      mode = "n";
      key = "[d";
      action.__raw = "function() vim.diagnostic.jump({ count = -1 }) end";
    }
    {
      mode = "n";
      key = "]d";
      action.__raw = "function() vim.diagnostic.jump({ count = 1 }) end";
    }
    {
      mode = "n";
      key = "<leader>mc";
      action.__raw = "function() require('metals').commands() end";
    }
    {
      mode = "n";
      key = "<leader>mh";
      action.__raw = "function() require('metals').hover_worksheet() end";
    }
  ];
}
