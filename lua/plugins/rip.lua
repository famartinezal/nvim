-- Buscar y reemplazar: una sola herramienta, la más sencilla. Una ventana con la palabra bajo
-- el cursor ya escrita, el resultado a la vista mientras escribes y el número de coincidencias.
-- Busca texto literal (un punto es un punto); Ctrl+f cambia a expresiones regulares.
-- Se quitaron el reemplazo de searchbox y grug-far (2026-12-10).
return {
  "chrisgrieser/nvim-rip-substitute",
  cmd = "RipSubstitute",
  opts = {
    popupWin = {
      border = "rounded",
      matchCountHlGroup = "Keyword",
    },
    prefill = {
      normal = "cursorWord",
      visual = "selectionFirstLine",
    },
    regexOptions = {
      startWithFixedStrings = true,
    },
    keymaps = {
      confirm = "<CR>",
      abort = "<Esc>",
      prevSubstitutionInHistory = "<Up>",
      nextSubstitutionInHistory = "<Down>",
    },
  },
  keys = {
    {
      "<leader>sr",
      function() require("rip-substitute").sub() end,
      mode = { "n", "x" },
      desc = "Buscar y reemplazar en el archivo (Enter aplica, Esc cancela)",
    },
  },
}
