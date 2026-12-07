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
    keymaps = {
      confirm = "<CR>",
      abort = "<Esc>",
      prevSubstitutionInHistory = "<Up>",
      nextSubstitutionInHistory = "<Down>",
    },
  },
  keys = {
    {
      "<leader>ss",
      function() require("rip-substitute").sub() end,
      mode = { "n", "x" },
      desc = "Buscar y reemplazar (búfer actual)",
    },
  },
}
