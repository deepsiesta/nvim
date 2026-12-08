vim.loader.enable()

local lze = setmetatable(require("lze"), getmetatable(require("lzextras")))
lze.register_handlers({ lze.lsp })
lze.h.lsp.set_ft_fallback(function(name)
  return (vim.lsp.config[name] or {}).filetypes or {}
end)

require("config.options")
require("config.keymaps")
require("config.autocmds")

-- Eager plugins
require("plugins.colorscheme")
require("plugins.snacks")
require("plugins.noice")
require("plugins.lualine")

-- Lazy plugin specs
lze.load({
  require("plugins.which-key"),
  require("plugins.gitsigns"),
  require("plugins.render-markdown"),
  require("plugins.treesitter"),
  require("plugins.mini"),
  require("plugins.blink-cmp"),
  require("plugins.lint"),
  require("plugins.extra"),
  require("plugins.lsp"),
  require("plugins.conform"),
})
