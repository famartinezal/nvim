return {
  {
    "folke/lazydev.nvim",
    ft = "lua",
    opts = {
      library = {
        { path = "luvit-meta/library", words = { "vim%.uv" } },
        -- wezterm-types se quitó: WezTerm no está instalado (se usa Windows Terminal y Herdr)
      },
    },
  },
  { "Bilal2453/luvit-meta", lazy = true },
}