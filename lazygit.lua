-- Floating lazygit rooted at the current buffer's repo (worktree-aware). Files opened from
-- lazygit land in this nvim (via $NVIM, see the nvim-remote preset) and the float closes.
local M = { config = {} }

local function git_root(dir)
  local out = vim.fn.systemlist({ "git", "-C", dir, "rev-parse", "--show-toplevel" })
  return vim.v.shell_error == 0 and out[1] or nil
end

-- Our defaults first, then the user's own lazygit config so it wins.
local function config_files()
  local files = { M.config.config }
  local dir = vim.fn.systemlist({ "lazygit", "-cd" })[1]
  local user = dir and (dir .. "/config.yml")
  if user and vim.uv.fs_stat(user) then
    table.insert(files, user)
  end
  return table.concat(vim.tbl_filter(function(f) return f end, files), ",")
end

---@param opts { filter: boolean, current: boolean }
function M.open(opts)
  local file = vim.api.nvim_buf_get_name(0)
  local dir = file ~= "" and vim.fs.dirname(file) or vim.fn.getcwd()
  local root = git_root(dir)
  if not root then
    return vim.notify("lazygit: not in a git repo", vim.log.levels.WARN)
  end
  local rel = file ~= "" and vim.fs.relpath(root, file) or nil

  local cmd = { "lazygit", "-p", root }
  local cfg = config_files()
  if cfg ~= "" then
    vim.list_extend(cmd, { "--use-config-file", cfg })
  end
  if opts.filter and rel then
    vim.list_extend(cmd, { "--filter", rel })
  end

  local width = math.floor(vim.o.columns * 0.9)
  local height = math.floor(vim.o.lines * 0.9)
  local buf = vim.api.nvim_create_buf(false, true)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    col = math.floor((vim.o.columns - width) / 2),
    row = math.floor((vim.o.lines - height) / 2),
    style = "minimal",
    border = "rounded",
  })
  vim.bo[buf].bufhidden = "wipe"
  local job = vim.fn.jobstart(cmd, {
    term = true,
    cwd = root,
    on_exit = function()
      if vim.api.nvim_win_is_valid(win) then
        vim.api.nvim_win_close(win, true)
      end
    end,
  })
  vim.cmd("startinsert")

  -- `nvim --remote-tab` (the edit preset) opens a tab: drop the float so the file is visible.
  vim.api.nvim_create_autocmd("TabNewEntered", {
    once = true,
    callback = function()
      if vim.api.nvim_win_is_valid(win) then
        vim.api.nvim_win_close(win, true)
      end
    end,
  })

  -- lazygit cannot be told which file to select: type its Files-panel
  -- search (`/path<CR>`) so the list narrows to the current file.
  if opts.current and rel then
    vim.defer_fn(function()
      pcall(vim.api.nvim_chan_send, job, "/" .. rel .. "\r")
    end, 200)
  end
end

---@param opts { config?: string }
function M.setup(opts)
  M.config = opts or {}
  vim.keymap.set("n", "<leader>gG", function() M.open({ filter = false, current = true }) end,
    { desc = "Lazygit on current file" })
  vim.keymap.set("n", "<leader>gL", function() M.open({ filter = true, current = true }) end,
    { desc = "Lazygit file history" })
end

return M
