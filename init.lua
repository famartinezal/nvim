-- Ensure default K doesn't trigger :help/:Man or pydoc
vim.o.keywordprg = ""

-- Explicitly set leader keys early to ensure mappings work
vim.g.mapleader = " "
vim.g.maplocalleader = ","

require("config.rutas").agregar_rtools()
require("config.nodejs").setup()
require("config.lazy")
-- Load lightweight citations module (commands + keymaps)
pcall(function() require("config.citations_simple").setup() end)
-- Load UI fixes (cmdline popup, window sizing)
require("config.ui-fixes")

-- Estilos CopilotChat
vim.api.nvim_set_hl(0, "CopilotChatHeader", { fg = "#7C3AED", bold = true })
vim.api.nvim_set_hl(0, "CopilotChatSeparator", { fg = "#374151" })
