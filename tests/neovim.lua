local failures = {}

local function check(cond, msg)
  if not cond then
    table.insert(failures, msg)
  end
end

local function check_vim_error(stage)
  if vim.v.errmsg ~= "" then
    table.insert(failures, string.format("[%s] Vim error: %s", stage, vim.v.errmsg))
    vim.v.errmsg = ""
  end
end

local orig_notify = vim.notify
vim.notify = function(msg, level, opts)
  if level == vim.log.levels.ERROR then
    table.insert(failures, "Notification error: " .. tostring(msg))
  end
  return orig_notify(msg, level, opts)
end

local function sorted_keys(tbl)
  local keys = vim.tbl_keys(tbl)
  table.sort(keys)
  return keys
end

local function check_core_startup()
  local eager_modules = {
    "lze",
    "lzextras",
    "tokyonight",
    "nvim-web-devicons",
    "snacks",
    "noice",
    "lualine",
    "nvim-treesitter",
  }
  for _, mod in ipairs(eager_modules) do
    local ok, err = pcall(require, mod)
    check(ok, string.format("Failed to require eager module '%s': %s", mod, tostring(err)))
  end

  check(vim.g.loaded_sleuth == 1, "vim-sleuth did not load")

  local header = Snacks and Snacks.config and Snacks.config.dashboard and Snacks.config.dashboard.preset.header or ""
  check(#header > 0, "Snacks dashboard header is empty (missing assets/logo.txt or assets/title.txt)")
  check(#vim.api.nvim_get_runtime_file("assets/logo.txt", false) > 0, "Missing runtime file assets/logo.txt")
  check(#vim.api.nvim_get_runtime_file("assets/title.txt", false) > 0, "Missing runtime file assets/title.txt")
end

local function check_nix_plugin_parity(lze)
  local ok, nix_info = pcall(require, vim.g.nix_info_plugin_name or "nix-info")
  check(ok and vim.is_callable(nix_info), "nix-info plugin not available")
  if not ok then
    return
  end

  local start_plugins = nix_info({}, "plugins", "start")
  local lazy_plugins = nix_info({}, "plugins", "lazy")
  for _, name in ipairs(sorted_keys(lazy_plugins)) do
    if not start_plugins[name] then
      check(lze.state[name] ~= nil, string.format("Lazy Nix plugin '%s' has no lze spec registered", name))
    end
  end
end

local function check_events_and_filetypes()
  vim.api.nvim_exec_autocmds("User", { pattern = "DeferredUIEnter" })

  for _, ft in ipairs({ "lua", "nix" }) do
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_set_current_buf(buf)
    vim.bo[buf].filetype = ft
    check(
      vim.treesitter.highlighter.active[buf] ~= nil,
      string.format("Treesitter highlighter did not attach for filetype '%s'", ft)
    )
    if ft == "lua" then
      vim.api.nvim_exec_autocmds("BufReadPost", { buffer = buf })
      vim.api.nvim_exec_autocmds("InsertEnter", { buffer = buf })
      vim.api.nvim_exec_autocmds("CmdlineEnter", {})
    end
    vim.api.nvim_buf_delete(buf, { force = true })
  end
end

local function collect_lsp_names(lze)
  local lsp_names = {}
  local snapshot = -lze.state
  for _, name in ipairs(sorted_keys(snapshot)) do
    local spec = snapshot[name]
    if type(spec) == "table" and type(spec.lsp) == "table" then
      table.insert(lsp_names, name)
    end
  end
  return lsp_names
end

local function check_all_lze_specs(lze, lsp_names)
  local snapshot = -lze.state

  for _, name in ipairs(sorted_keys(snapshot)) do
    local spec = snapshot[name]
    if spec ~= false then
      local ok, err = pcall(lze.trigger_load, name)
      check(ok, string.format("Failed to trigger_load '%s': %s", name, tostring(err)))
      check(lze.state(name) == false, string.format("Plugin '%s' remained unloaded after trigger_load", name))
    end
  end

  for _, lsp in ipairs(lsp_names) do
    local cfg = vim.lsp.config[lsp]
    check(cfg ~= nil, string.format("LSP config missing for '%s'", lsp))
    if cfg then
      check(
        type(cfg.filetypes) == "table" and #cfg.filetypes > 0,
        string.format("LSP '%s' has no filetypes (set_ft_fallback may have failed)", lsp)
      )
      if type(cfg.cmd) == "table" and type(cfg.cmd[1]) == "string" then
        check(
          vim.fn.executable(cfg.cmd[1]) == 1,
          string.format("LSP '%s' executable '%s' not found on PATH", lsp, cfg.cmd[1])
        )
      end
    end
  end
end

local function check_treesitter_and_tools()
  for _, lang in ipairs({ "lua", "nix", "markdown", "rust", "python", "typescript" }) do
    check(vim.treesitter.language.add(lang), string.format("Missing Treesitter parser for '%s'", lang))
    check(
      vim.treesitter.query.get(lang, "highlights") ~= nil,
      string.format("Missing Treesitter highlights query for '%s'", lang)
    )
  end

  local ok_conform, conform = pcall(require, "conform")
  check(ok_conform, "Failed to require 'conform'")
  if ok_conform then
    local seen = {}
    for _, ft in ipairs(sorted_keys(conform.formatters_by_ft)) do
      local buf = vim.api.nvim_create_buf(false, true)
      vim.bo[buf].filetype = ft
      for _, fmt in ipairs(conform.formatters_by_ft[ft]) do
        if not seen[fmt] then
          seen[fmt] = true
          local info = conform.get_formatter_info(fmt, buf)
          check(
            info and info.available,
            string.format("Conform formatter '%s' (%s) not available on PATH", fmt, info and info.command or "?")
          )
        end
      end
      vim.api.nvim_buf_delete(buf, { force = true })
    end
  end

  for _, bin in ipairs({ "rg", "fd", "git", "lazygit" }) do
    check(vim.fn.executable(bin) == 1, string.format("Core runtime tool '%s' not found on PATH", bin))
  end
end

local function flush_events()
  local flushed = false
  vim.schedule(function()
    flushed = true
  end)
  check(
    vim.wait(1000, function()
      return flushed
    end),
    "Timed out waiting for scheduled callbacks"
  )
end

check_vim_error("startup")

local ok_lze, lze = pcall(require, "lze")
check(ok_lze, "Failed to require 'lze'")

check_core_startup()
if ok_lze then
  check_nix_plugin_parity(lze)
  local lsp_names = collect_lsp_names(lze)
  check_events_and_filetypes()
  check_all_lze_specs(lze, lsp_names)
end
check_treesitter_and_tools()

flush_events()
check_vim_error("teardown")

if #failures > 0 then
  io.stderr:write("Neovim check failed:\n  - " .. table.concat(failures, "\n  - ") .. "\n")
  os.exit(1)
end

os.exit(0)
