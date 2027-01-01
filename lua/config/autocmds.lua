-- Autocomandos propios. Los de LazyVim se cargan solos:
-- https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua

-- Tablas: sin corrector ortográfico ni ajuste de línea, para leerlas por columnas
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "csv", "tsv" },
  callback = function()
    vim.opt_local.spell = false
    vim.opt_local.wrap = false
  end,
})
