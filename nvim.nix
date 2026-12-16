{
  pkgs,
  scalaTools,
  jdk,
  neovim,
  ...
}:
let
  # Lazygit opens files in the running nvim (needs $NVIM, which a :terminal sets). The user's own
  # lazygit config, if any, is layered on top in lazygit.lua.
  lazygitConfig = pkgs.writeText "lazygit.yml" ''
    os:
      editPreset: nvim-remote
  '';
in
{
  package = neovim;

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
    cursorline = true;
    scrolloff = 8;
    splitright = true;
    splitbelow = true;
    ignorecase = true;
    smartcase = true;
    undofile = true;
    mouse = "a";
    clipboard = "unnamedplus";
    # Metals status in the cmdline area; recommended by nvim-metals.
    shortmess.__raw = ''vim.o.shortmess .. "c"'';
  };

  colorschemes.catppuccin.enable = true;

  diagnostic.settings = {
    virtual_text = true;
    severity_sort = true;
    float.border = "rounded";
  };

  plugins = {
    web-devicons.enable = true;
    lualine.enable = true;
    gitsigns = {
      enable = true;
      settings.on_attach.__raw = ''
        function(bufnr)
          local gs = require("gitsigns")
          local map = function(mode, lhs, rhs, desc)
            vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
          end
          map("n", "]c", function() gs.nav_hunk("next") end, "Next hunk")
          map("n", "[c", function() gs.nav_hunk("prev") end, "Previous hunk")
          map("n", "<leader>hp", gs.preview_hunk, "Preview hunk")
          map("n", "<leader>hs", gs.stage_hunk, "Stage hunk")
          map("n", "<leader>hr", gs.reset_hunk, "Reset hunk")
          map("n", "<leader>hb", gs.blame_line, "Blame line")
        end
      '';
    };
    which-key = {
      enable = true;
      settings.spec = [
        {
          __unkeyed-1 = "<leader>b";
          group = "Buffer";
        }
        {
          __unkeyed-1 = "<leader>c";
          group = "Code";
        }
        {
          __unkeyed-1 = "<leader>d";
          group = "Debug";
        }
        {
          __unkeyed-1 = "<leader>f";
          group = "Find";
        }
        {
          __unkeyed-1 = "<leader>g";
          group = "Git";
        }
        {
          __unkeyed-1 = "<leader>h";
          group = "Git hunk";
        }
        {
          __unkeyed-1 = "<leader>m";
          group = "Metals";
        }
        {
          __unkeyed-1 = "<leader>x";
          group = "Trouble / fix";
        }
      ];
    };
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
      extensions.fzf-native.enable = true;
      keymaps = {
        "<leader>ff" = "find_files";
        "<leader>fg" = "live_grep";
        "<leader>fb" = "buffers";
        "<leader>fd" = "diagnostics";
        "<leader>fs" = "lsp_document_symbols";
        "<leader>fw" = "lsp_dynamic_workspace_symbols";
        "<leader>gc" = "git_commits";
        "<leader>gb" = "git_branches";

        # Same search keys as the main config.
        "<leader>?" = {
          action = "oldfiles";
          options.desc = "Recently opened files";
        };
        "<leader><space>" = {
          action = "buffers";
          options.desc = "Find existing buffers";
        };
        "<leader>gf" = {
          action = "git_files";
          options.desc = "Search Git Files";
        };
        "<leader>sf" = {
          action = "find_files";
          options.desc = "Search Files";
        };
        "<leader>sh" = {
          action = "help_tags";
          options.desc = "Search Help";
        };
        "<leader>sw" = {
          action = "grep_string";
          options.desc = "Search current Word";
        };
        "<leader>sg" = {
          action = "live_grep";
          options.desc = "Search by Grep";
        };
        "<leader>sd" = {
          action = "diagnostics";
          options.desc = "Search Diagnostics";
        };
        "<leader>sr" = {
          action = "resume";
          options.desc = "Search Resume";
        };
        "<leader>sk" = {
          action = "keymaps";
          options.desc = "Search Keymaps";
        };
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
    dap-virtual-text.enable = true;

    # Format: scalafmt where a .scalafmt.conf exists, otherwise Metals' formatter (LSP fallback).
    conform-nvim = {
      enable = true;
      settings = {
        format_on_save = {
          timeout_ms = 3000;
          lsp_format = "fallback";
        };
        formatters_by_ft = {
          scala = [ "scalafmt" ];
          sbt = [ "scalafmt" ];
          nix = [ "nixfmt" ];
          lua = [ "stylua" ];
        };
      };
    };

    neo-tree = {
      enable = true;
      settings.filesystem.follow_current_file.enabled = true;
    };
    bufferline = {
      enable = true;
      settings.options = {
        diagnostics = "nvim_lsp";
        always_show_bufferline = false;
      };
    };
    trouble.enable = true;
    fidget.enable = true; # Metals import/compile progress
    nvim-surround.enable = true;
    comment.enable = true;
    mini = {
      enable = true;
      modules.indentscope.draw.delay = 100;
    };

    # Whole-branch review view; gitsigns is hunk-level and lazygit is a staging UI.
    diffview.enable = true;
  };

  # nixvim's `lsp.servers.metals` (also `plugins.lsp.servers.metals`) is only the bare lspconfig
  # wrapper. nvim-metals does more -- build import, compile, worksheets, tree view, DAP -- and its
  # docs say not to run both, so Metals is wired through nvim-metals here.
  extraPlugins = [
    pkgs.vimPlugins.nvim-metals
    pkgs.vimPlugins.plenary-nvim
    pkgs.vimPlugins.vim-fugitive
    pkgs.vimPlugins.vim-rhubarb
  ];

  extraFiles."lua/lazygit_file.lua".source = ./lazygit.lua;

  extraConfigLua = ''
    require("lazygit_file").setup({ config = "${lazygitConfig}" })

    -- telescope races its results window on descending pickers (lsp_document_symbols) and
    -- nvim_win_set_cursor throws "Invalid cursor line" inside a schedule_wrap; guard the moves.
    do
      local api = vim.api
      local Picker = require("telescope.pickers")._Picker
      Picker.get_result_completor = function(self, results_bufnr, _, prompt, status_updater)
        return vim.schedule_wrap(function()
          if self.closed == true or self:is_done() then
            return
          end
          self:_do_selection(prompt)
          status_updater({ completed = true })
          self:clear_extra_rows(results_bufnr)
          self.sorter:_finish(prompt)
          local function set_cursor(pos)
            pcall(api.nvim_win_set_cursor, self.results_win, pos)
          end
          if self.sorting_strategy == "descending" then
            local rows = api.nvim_win_get_height(self.results_win)
            set_cursor({ self.max_results - rows, 1 })
            set_cursor({ self.max_results, 1 })
          else
            set_cursor({ 1, 0 })
          end
          self:_on_complete()
        end)
      end
    end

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

  keymaps =
    let
      raw = key: fn: desc: {
        mode = "n";
        inherit key;
        action.__raw = fn;
        options.desc = desc;
      };
      cmd = key: c: desc: {
        mode = "n";
        inherit key;
        action = "<cmd>${c}<CR>";
        options.desc = desc;
      };
      fix =
        kind:
        "function() vim.lsp.buf.code_action({ context = { only = { '${kind}' }, diagnostics = {} }, apply = true }) end";
    in
    [
      (raw "gd" "vim.lsp.buf.definition" "Definition")
      (raw "gr" "vim.lsp.buf.references" "References")
      (raw "gi" "vim.lsp.buf.implementation" "Implementation")
      (raw "K" "vim.lsp.buf.hover" "Hover")
      (raw "<leader>rn" "vim.lsp.buf.rename" "Rename")
      (raw "<leader>ca" "vim.lsp.buf.code_action" "Code action")
      (raw "<leader>cf"
        "function() require('conform').format({ async = true, lsp_format = 'fallback' }) end"
        "Format"
      )
      (raw "[d" "function() vim.diagnostic.jump({ count = -1 }) end" "Previous diagnostic")
      (raw "]d" "function() vim.diagnostic.jump({ count = 1 }) end" "Next diagnostic")

      # Imports / scalafix via Metals code actions.
      (raw "<leader>xi" (fix "source.organizeImports") "Organize imports")
      (raw "<leader>xf" (fix "source.fixAll") "Fix all (scalafix)")

      (raw "<leader>mc" "function() require('metals').commands() end" "Metals commands")
      (raw "<leader>mh" "function() require('metals').hover_worksheet() end" "Worksheet hover")
      (raw "<leader>mt" "function() require('metals.tvp').toggle_tree_view() end" "Toggle tree view")
      (raw "<leader>mi" "function() vim.cmd('MetalsImportBuild') end" "Import build")

      # Files / buffers / diagnostics.
      (cmd "<leader>e" "Neotree toggle" "Explorer")
      (cmd "<S-h>" "BufferLineCyclePrev" "Previous buffer")
      (cmd "<S-l>" "BufferLineCycleNext" "Next buffer")
      (cmd "<leader>bd" "bdelete" "Delete buffer")
      (cmd "<leader>xx" "Trouble diagnostics toggle" "Diagnostics (Trouble)")

      # Git. <leader>gg is plain lazygit; gG/gL (lazygit.lua) aim it at the current file.
      (raw "<leader>gg" "function() require('lazygit_file').open({ filter = false, current = false }) end"
        "Lazygit"
      )
      (cmd "<leader>gd" "DiffviewOpen" "Diff working tree")
      (cmd "<leader>gh" "DiffviewFileHistory %" "File history")
      (cmd "<leader>gH" "DiffviewFileHistory" "Branch history")
      (cmd "<leader>gq" "DiffviewClose" "Close diff view")
    ];
}
