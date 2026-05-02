return {
  "rhart92/codex.nvim",
  lazy = false,
  priority = 1000,
  dependencies = {
    "nvim-lua/plenary.nvim",
  },
  opts = {
    backend = "copilot",
    window = {
      border = "rounded",
      width = 0.45,
      height = 0.6,
      title_pos = "center",
      title = " Codex",
    },
    quickfix = {
      enable = true,
      title = "Codex",
    },
  },
  keys = {
    {
      "<leader>Ia",
      function()
        require("codex").toggle()
      end,
      desc = "Codex: Alternar chat",
    },
    {
      "<leader>Ii",
      function()
        require("codex").prompt("Explain @selection")
      end,
      mode = { "n", "v" },
      desc = "Codex: Explicar código",
    },
    {
      "<leader>Ir",
      function()
        require("codex").prompt("Review @selection")
      end,
      mode = { "n", "v" },
      desc = "Codex: Revisar código",
    },
    {
      "<leader>It",
      function()
        require("codex").prompt("Generate tests for @selection")
      end,
      mode = { "n", "v" },
      desc = "Codex: Generar tests",
    },
    {
      "<leader>Ic",
      function()
        require("codex").prompt("Generate commit message")
      end,
      desc = "Codex: Commit message",
    },
  },
}
