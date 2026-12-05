-- Cursores múltiples: Ctrl+n selecciona la palabra y la siguiente igual;
-- después, q salta una, Q la quita y c las cambia todas.
return {
  "mg979/vim-visual-multi",
  branch = "master",
  event = { "BufReadPost", "BufNewFile" },
  init = function()
    vim.g.VM_silent_exit = 1
    vim.g.VM_show_warnings = 0
  end,
}
