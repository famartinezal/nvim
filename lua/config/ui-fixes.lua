-- UI Fixes: Asegurar que nvim use todo el espacio de la consola
-- y corregir problemas visuales

-- ===================================================================
-- FIX 1: Asegurar que nvim ocupe toda la consola
-- ===================================================================

-- NO establecer columns/lines para que nvim use automáticamente
-- el tamaño de la terminal (comentado porque 0 no es válido)
-- vim.opt.columns y vim.opt.lines se dejan sin tocar
-- para que nvim los detecte automáticamente del terminal

-- Actualizar el tamaño de la ventana al redimensionar la terminal
vim.api.nvim_create_autocmd({ "VimResized" }, {
  group = vim.api.nvim_create_augroup("resize_splits", { clear = true }),
  callback = function()
    vim.cmd("tabdo wincmd =")
  end,
})

-- ===================================================================
-- FIX 2: Wildmenu con popup flotante para cmdline
-- ===================================================================

-- ✅ CRÍTICO: Habilitar popup menu para wildmenu (cmdline)
vim.opt.wildmenu = true
vim.opt.wildmode = "longest:full,full"  -- Autocompletado inteligente
vim.opt.wildoptions = "pum"  -- ✨ Popup flotante nativo para cmdline

-- Altura del popup
vim.opt.pumheight = 15  -- Máximo 15 items visibles
vim.opt.pumwidth = 20   -- Ancho mínimo del popup menu
vim.opt.pumblend = 10   -- Transparencia del popup (0-30)

-- Ignorar archivos innecesarios en autocompletado de archivos
vim.opt.wildignore:append({
  "*.o", "*.obj", "*.dll", "*.exe",
  "*.so", "*.dylib",
  "*.pyc", "*.pyo",
  "*.class",
  "*.swp", "*.swo",
  ".git/*", ".hg/*", ".svn/*",
  "node_modules/*",
  "__pycache__/*",
  ".cache/*",
  "*.rdb", "*.rdx", "*.RData",
})

-- ===================================================================
-- FIX 3: Deshabilitar mensajes innecesarios en cmdline
-- ===================================================================

-- Reducir mensajes verbosos
vim.opt.shortmess:append({
  c = true,  -- No mostrar mensajes de completado
  S = true,  -- No mostrar líneas de búsqueda
})

-- ===================================================================
-- FIX 4: Cmdline oculta (fine-cmdline usa popup flotante centrado)
-- ===================================================================

-- Ocultar cmdline nativa (fine-cmdline muestra popup centrado)
vim.opt.cmdheight = 0  -- ✨ Oculta para que solo se vea popup de fine-cmdline

return {}
