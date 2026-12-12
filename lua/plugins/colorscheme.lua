local function setup_theme_selector()
  local themes = {
    { label = "Nord - azul ártico, oscuro y sobrio", colorscheme = "nord" },
    { label = "Catppuccin Frappé - lectura oscura", colorscheme = "catppuccin-frappe" },
    { label = "Kanagawa Wave - oscuro y cálido", colorscheme = "kanagawa-wave" },
    { label = "Kanagawa Lotus - claro", colorscheme = "kanagawa-lotus" },
    { label = "Catppuccin Mocha - oscuro y suave", colorscheme = "catppuccin-mocha" },
    { label = "Catppuccin Latte - claro", colorscheme = "catppuccin-latte" },
    { label = "Gentleman Kanagawa Blur", colorscheme = "gentleman-kanagawa-blur" },
    { label = "Oldworld - oscuro y terroso", colorscheme = "oldworld" },
  }

  pcall(vim.api.nvim_del_user_command, "ThemeSelect")
  vim.api.nvim_create_user_command("ThemeSelect", function()
    vim.ui.select(themes, {
      prompt = "Elige un tema",
      format_item = function(theme)
        return theme.label
      end,
    }, function(theme)
      if theme then
        vim.cmd.colorscheme(theme.colorscheme)
        vim.notify("Tema activo: " .. theme.label, vim.log.levels.INFO)
      end
    end)
  end, { desc = "Elegir tema de color" })

  vim.keymap.set("n", "<leader>uT", "<cmd>ThemeSelect<cr>", { desc = "UI: Elegir tema" })
end

return {
  -- Tema por defecto desde 2026-12-12 (antes: catppuccin-frappe, sigue en <leader>uT)
  {
    "gbprod/nord.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      terminal_colors = true,
    },
  },

  {
    "catppuccin/nvim",
    name = "catppuccin",
    priority = 1000,
    opts = {
      flavour = "frappe",
      transparent_background = false,
      term_colors = true,
      -- Lista fija en vez de revisar todos los plugins en cada arranque (~70 ms).
      -- Se suma a la de LazyVim; son las que la detección automática encontraba
      -- y LazyVim no incluye. Si instalas un plugin con integración, agrégalo aquí.
      auto_integrations = false,
      integrations = {
        render_markdown = true,
        blink_cmp = { enabled = true, style = "bordered" },
        dap = true,
        dap_ui = true,
        ufo = true,
      },
    },
  },

  {
    "Gentleman-Programming/gentleman-kanagawa-blur",
    name = "gentleman-kanagawa-blur",
    priority = 1000,
    lazy = true,
  },

  {
    "Alan-TheGentleman/oldworld.nvim",
    lazy = true,
    priority = 1000,
    opts = {},
  },

  {
    "rebelot/kanagawa.nvim",
    priority = 1000,
    lazy = true,
    config = function()
      require("kanagawa").setup({
        compile = false,
        undercurl = true,
        commentStyle = { italic = true },
        functionStyle = {},
        keywordStyle = { italic = true },
        statementStyle = { bold = true },
        typeStyle = {},
        transparent = false,
        dimInactive = false,
        terminalColors = true,
        theme = "wave",
        background = { dark = "wave", light = "lotus" },
      })
    end,
  },

  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "nord",
    },
    config = function(_, opts)

      setup_theme_selector()
      require("lazyvim.config").setup(opts)
    end,
  },
}
