vim.loader.enable()

local lze = setmetatable(require("lze"), getmetatable(require("lzextras")))
lze.register_handlers({ lze.lsp })
lze.h.lsp.set_ft_fallback(function(name)
  return (vim.lsp.config[name] or {}).filetypes or {}
end)

require("config.options")
require("config.keymaps")
require("config.autocmds")

-- Eager UI & core plugins
require("plugins.ui.colorscheme")
require("plugins.ui.snacks")
require("plugins.ui.noice")
require("plugins.ui.lualine")

-- Lazy plugin specs
lze.load({
  -- UI
  require("plugins.ui.which-key"),
  require("plugins.ui.gitsigns"),
  require("plugins.ui.render-markdown"),

  -- Coding
  require("plugins.coding.treesitter"),
  require("plugins.coding.mini"),
  require("plugins.coding.blink-cmp"),
  require("plugins.coding.lint"),
  require("plugins.coding.extra"),

  -- LSP & Formatting
  require("plugins.lsp.lsp"),
  require("plugins.lsp.conform"),
})
