return {
  "MeanderingProgrammer/render-markdown.nvim",
  ft = { "markdown", "md", "quarto", "rmd" },
  dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-mini/mini.nvim" }, -- if you use the mini.nvim suite
  ---@module 'render-markdown'
  ---@type render.md.UserConfig
  opts = {
    heading = {
      enabled = true,
      sign = true,
      icons = { "① ", "② ", "③ ", "④ ", "⑤ ", "⑥ " },
      left_pad = 1,
    },
    bullet = {
      enabled = true,
      icons = { "●", "○", "◆", "◇" },
      right_pad = 1,
      highlight = "render-markdownBullet",
    },
  },
  config = function(_, opts)
    require("render-markdown").setup(opts)

    local group = vim.api.nvim_create_augroup("render_markdown_treesitter", { clear = true })
    vim.api.nvim_create_autocmd("FileType", {
      group = group,
      pattern = { "markdown", "quarto", "rmarkdown" },
      callback = function(event)
        if not vim.treesitter.highlighter.active[event.buf] then
          pcall(vim.treesitter.start, event.buf, "markdown")
        end
      end,
    })
  end,
}
