if vim.v.errmsg ~= "" then
  io.stderr:write("Vim error: " .. vim.v.errmsg .. "\n")
  os.exit(1)
end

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
  if not ok then
    io.stderr:write("Failed to require eager module " .. mod .. ": " .. tostring(err) .. "\n")
    os.exit(1)
  end
end

local lazy_plugins = {
  { "which-key.nvim", "which-key" },
  { "gitsigns.nvim", "gitsigns" },
  { "render-markdown.nvim", "render-markdown" },
  { "blink.cmp", "blink.cmp" },
  { "nvim-lint", "lint" },
  { "mini.nvim", "mini.ai" },
  { "nvim-ts-context-commentstring", "ts_context_commentstring" },
  { "nvim-treesitter-textobjects", "nvim-treesitter-textobjects" },
  { "nvim-ts-autotag", "nvim-ts-autotag" },
  { "todo-comments.nvim", "todo-comments" },
  { "fidget.nvim", "fidget" },
  { "typescript-tools.nvim", "typescript-tools" },
  { "lazydev.nvim", "lazydev" },
  { "conform.nvim", "conform" },
}

local orig_notify = vim.notify
local notify_errors = {}
vim.notify = function(msg, level, opts)
  if level == vim.log.levels.ERROR then
    table.insert(notify_errors, tostring(msg))
  end
  return orig_notify(msg, level, opts)
end

local lze = require("lze")
lze.trigger_load("nvim-lspconfig")
if #vim.api.nvim_get_runtime_file("lsp/lua_ls.lua", false) == 0 then
  io.stderr:write("Failed to load nvim-lspconfig runtime files\n")
  os.exit(1)
end

for _, entry in ipairs(lazy_plugins) do
  local plugin_name, mod = entry[1], entry[2]
  lze.trigger_load(plugin_name)
  local ok, err = pcall(require, mod)
  if not ok then
    io.stderr:write("Failed to load lazy module " .. mod .. " (" .. plugin_name .. "): " .. tostring(err) .. "\n")
    os.exit(1)
  end
end

local flushed = false
vim.schedule(function()
  flushed = true
end)
vim.wait(1000, function()
  return flushed
end)
if #notify_errors > 0 then
  io.stderr:write("Notification errors:\n" .. table.concat(notify_errors, "\n") .. "\n")
  os.exit(1)
end

os.exit(0)
