-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- ===================================================================
-- CLIPBOARD CONFIGURATION - System clipboard integration
-- ===================================================================

-- Enable system clipboard integration (y/p sync with system clipboard)
vim.opt.clipboard = "unnamedplus"

-- Smooth scrolling configuration
vim.opt.smoothscroll = true
vim.opt.scrolloff = 8 -- Keep 8 lines visible when scrolling

-- Word wrap configuration
vim.opt.wrap = true -- Enable line wrapping
vim.opt.linebreak = true -- Break lines at word boundaries, not in middle of words
vim.opt.breakindent = true -- Preserve indentation when wrapping
vim.opt.showbreak = "↪ " -- Show this character at the start of wrapped lines
vim.opt.textwidth = 0 -- Don't auto-wrap while typing (0 = disabled)

-- Disable swap files to avoid annoying prompts
vim.opt.swapfile = false
vim.opt.updatetime = 250

-- Auto-reload files when changed externally
vim.opt.autoread = true

-- Native auto-save configuration (optimized)
vim.opt.autowrite = true -- Auto-save when switching buffers
-- vim.opt.autowriteall = true -- Disabled - can cause performance issues

-- Add vertical line at column 80
vim.opt.colorcolumn = "80"

-- Cursor: bloque en normal y visual, barra al escribir, subrayado al reemplazar (2026-12-18;
-- antes "a:ver10", barra fina en todo). En la terminal el grosor no se puede elegir: la
-- secuencia DECSCUSR solo pide forma (bloque, barra o subrayado) y el número se ignora.
-- El bloque además es la forma que smear-cursor espera en modo normal
-- (vertical_bar_cursor = false), así la estela termina en un cursor de su mismo tamaño.
vim.opt.guicursor = "n-v-c-sm:block,i-ci-ve:ver25,r-cr-o:hor20"

-- Folding defaults: do NOT create folds automatically on open
vim.o.foldmethod = "manual"
vim.o.foldenable = false
vim.o.foldlevel = 99
vim.o.foldlevelstart = 99

-- ===================================================================
-- AUTO-RELOAD CONFIGURATION - No confirmation prompts
-- ===================================================================

-- Sin archivos de respaldo ni avisos de recarga
vim.opt.backup = false
vim.opt.writebackup = false

-- Silenciar confirmaciones de archivo
vim.opt.shortmess:append("F")  -- No mostrar info de archivo al editar

-- ===================================================================
-- BÓVEDA DE OBSIDIAN - No reformatear las notas al guardar
-- ===================================================================

-- Va aquí, y no en autocmds.lua, para registrarse antes que el formateador
vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile", "BufWritePre" }, {
  group = vim.api.nvim_create_augroup("boveda_sin_formato", { clear = true }),
  callback = function(ev)
    if require("config.rutas").en_boveda(vim.api.nvim_buf_get_name(ev.buf)) then
      vim.b[ev.buf].autoformat = false
    end
  end,
})

-- Corrector ortográfico: primero español, luego inglés (LazyVim lo deja solo en inglés)
vim.opt.spelllang = { "es", "en" }
