local documents = { "markdown", "quarto", "rmd", "rmarkdown" }

return {
  "MeanderingProgrammer/render-markdown.nvim",
  ft = documents,
  dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-mini/mini.nvim" },
  keys = {
    { "<leader>um", "<cmd>RenderMarkdown buf_toggle<cr>", ft = documents, desc = "Alternar formato del documento" },
    { "<leader>uM", "<cmd>RenderMarkdown buf_toggle<cr>", ft = documents, desc = "Alternar lectura y fuente" },
  },
  opts = function(_, opts)
    opts.file_types = vim.fn.uniq(vim.fn.sort(vim.list_extend(vim.deepcopy(opts.file_types or {}), documents)))
    opts.enabled = true
    opts.render_modes = { "n", "c" }
    opts.heading = { sign = false, icons = { "§ ", "◆ ", "◇ ", "› ", "› ", "› " }, position = "inline",
      width = "block", left_pad = 1, right_pad = 2 }
    opts.code = { sign = false, width = "block", left_pad = 1, right_pad = 2 }
    opts.pipe_table = { preset = "round", cell = "trimmed", padding = 1, wrap = true }
    opts.bullet = { icons = { "•", "◦", "▪" } }
    opts.win_options = opts.win_options or {}
    for name, value in pairs({ number = false, relativenumber = false, colorcolumn = "", showbreak = "  " }) do
      opts.win_options[name] = { default = vim.o[name], rendered = value }
    end
    return opts
  end,
  config = function(_, opts)
    vim.treesitter.language.register("markdown", { "quarto", "rmd", "rmarkdown" })
    require("render-markdown").setup(opts)
  end,
}
