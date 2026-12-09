return {
  {
    "L3MON4D3/LuaSnip",
    build = vim.fn.executable("make") == 1 and "make install_jsregexp" or nil,
    dependencies = {
      {
        "rafamadriz/friendly-snippets",
        config = function()
          require("luasnip.loaders.from_vscode").lazy_load()
        end,
      },
    },
    opts = {
      history = true,
      delete_check_events = "TextChanged",
    },
    keys = {
      {
        "<tab>",
        function()
          return require("luasnip").jumpable(1) and "<Plug>luasnip-jump-next" or "<tab>"
        end,
        expr = true,
        silent = true,
        mode = "i",
      },
      {
        "<tab>",
        function()
          require("luasnip").jump(1)
        end,
        mode = "s",
      },
      {
        "<s-tab>",
        function()
          require("luasnip").jump(-1)
        end,
        mode = { "i", "s" },
      },
    },
    config = function(_, opts)
      local ls = require("luasnip")
      ls.setup(opts)

      -- Quarto también ofrece los snippets de Markdown, Python y R.
      ls.filetype_extend("quarto", { "markdown", "python", "r" })
      ls.filetype_extend("rmd", { "r", "markdown" })
      ls.filetype_extend("tex", { "latex" })

      -- Carga la colección JSON del usuario; LuaSnip observa los JSON y el manifiesto.
      local carpeta = vim.fs.joinpath(require("config.rutas").config, "snippets")
      require("luasnip.loaders.from_vscode").lazy_load({ paths = { carpeta } })

      -- Diagnóstico de los snippets disponibles para el tipo de archivo actual.
      vim.api.nvim_create_user_command("SnippetTest", function()
        local ft = vim.bo.filetype
        local snippets = ls.get_snippets(ft) or {}
        print(("Snippets para %s: %d"):format(ft, #snippets))
        for _, snippet in ipairs(snippets) do
          print(("  %s — %s"):format(snippet.trigger or "", snippet.description or "Sin descripción"))
        end
      end, { desc = "Listar snippets disponibles para el tipo de archivo actual" })
    end,
  },
}
