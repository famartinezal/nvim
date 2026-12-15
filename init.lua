-- Ensure default K doesn't trigger :help/:Man or pydoc
vim.o.keywordprg = ""

-- Explicitly set leader keys early to ensure mappings work
vim.g.mapleader = " "
vim.g.maplocalleader = ","

-- Ningún plugin usa Python por dentro; sin esto, abrir un .py tarda más de un segundo extra
vim.g.loaded_python3_provider = 0
-- Ningún plugin usa los servicios remotos de Node, Perl o Ruby
vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0

-- Rtools (make y gcc) se busca después de abrir la pantalla: tarda unos 100 ms
vim.api.nvim_create_autocmd("User", {
  pattern = "VeryLazy",
  once = true,
  callback = function() require("config.rutas").agregar_rtools() end,
})
require("config.lazy")
-- Load lightweight citations module (commands + keymaps)
pcall(function() require("config.citations_simple").setup() end)
-- Elegir el entorno con el que se ejecuta y se compila: uv, Pixi, rv... (F9)
require("config.entornos").setup()
-- Enviar código a una consola en otro panel de Herdr
require("config.consola").setup()
-- Menú de Colab: terminal, archivos, estado y sesiones (Espacio C)
require("config.colab").setup()
-- Abrir, ejecutar y ver cuadernos de Jupyter y Colab
require("config.cuadernos").setup()
-- Vista previa y compilación de Quarto y Typst (F7 y F8)
require("config.documentos").setup()
-- Sumatra devuelve el cursor al archivo fuente mediante el servidor RPC activo de Nvim.
require("config.sumatra_sync").setup()
-- Load UI fixes (cmdline popup, window sizing)
require("config.ui-fixes")
-- Pantalla de inicio: cargar los complementos de archivo mientras está a la vista
require("config.precarga").setup()

-- Estilos CopilotChat
vim.api.nvim_set_hl(0, "CopilotChatHeader", { fg = "#7C3AED", bold = true })
vim.api.nvim_set_hl(0, "CopilotChatSeparator", { fg = "#374151" })
