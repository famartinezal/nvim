-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
-- Add any additional autocmds here

-- CRITICAL: Fix LaTeXtoUnicode errors by disabling problematic functions
vim.api.nvim_create_autocmd("VimEnter", {
  callback = function()
    -- Globally disable all LaTeX to Unicode functionality to prevent errors
    vim.g.latex_to_unicode_auto = 0
    vim.g.latex_to_unicode_eager = 0
    vim.g.latex_to_unicode_tab = 0
    vim.g.vimtex_complete_enabled = 0
    vim.g.vimtex_imaps_enabled = 0
    vim.g["julia#latex_to_unicode#enabled"] = 0

    -- Remove any existing LaTeX to Unicode autocommands
    pcall(function()
      vim.cmd("augroup LaTeXtoUnicodeGroup")
      vim.cmd("autocmd!")
      vim.cmd("augroup END")
    end)

    -- Clear any problematic functions
    pcall(function()
      vim.fn["LaTeXtoUnicode#Refresh"] = function() end
    end)
  end,
})

-- Additional safeguard for TeX files only (more efficient)
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "tex", "latex", "quarto", "markdown" },
  callback = function()
    -- Only disable for relevant filetypes
    vim.g.latex_to_unicode_auto = 0
    vim.g.vimtex_complete_enabled = 0
    vim.g.vimtex_imaps_enabled = 0
  end,
})
