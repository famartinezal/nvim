local documents = { "markdown", "quarto", "rmd", "rmarkdown" }

return {
  "MeanderingProgrammer/render-markdown.nvim",
  ft = documents,
  dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-mini/mini.nvim" },
  keys = {
    { "<leader>um", "<cmd>RenderMarkdown buf_toggle<cr>", ft = documents, desc = "Alternar formato del documento" },
  },
  opts = function(_, opts)
    opts.file_types = vim.fn.uniq(vim.fn.sort(vim.list_extend(vim.deepcopy(opts.file_types or {}), documents)))
    opts.enabled = true
    opts.render_modes = { "n", "c" }
    opts.heading = { sign = false, icons = { "§ ", "◆ ", "◇ ", "› ", "› ", "› " }, position = "inline",
      width = "block", left_pad = 1, right_pad = 2 }
    opts.code = { sign = false, width = "full", left_pad = 1, right_pad = 2 }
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
    -- Celdas ```{ojs} (Observable JS) de Quarto: son JavaScript. Sin esto no tenían
    -- colores de sintaxis ni ícono, y las guías de sangría salían sueltas.
    vim.treesitter.language.register("javascript", "ojs")
    -- Y el ícono de JavaScript en el encabezado de la celda (salía el de archivo genérico).
    -- El MiniIcons activo es el de mini.nvim, así que se agrega a su configuración actual.
    local ok, iconos = pcall(require, "mini.icons")
    if ok then
      local cfg = vim.deepcopy((_G.MiniIcons or {}).config or {})
      cfg.filetype = vim.tbl_extend("force", cfg.filetype or {}, { ojs = { glyph = "󰌞", hl = "MiniIconsYellow" } })
      iconos.setup(cfg)
    end
    require("render-markdown").setup(opts)
  end,
}
