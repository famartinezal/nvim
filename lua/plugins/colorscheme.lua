-- nightfox theme configuration with shared highlight utilities

-- Function to setup spell checking colors
local function setup_spell_colors()
  vim.api.nvim_create_autocmd("ColorScheme", {
    pattern = "*",
    callback = function()
      -- Enhanced spell checking colors that work across themes
      vim.api.nvim_set_hl(0, "SpellBad", {
        fg = "#ff6b6b",
        undercurl = true,
        sp = "#ff6b6b",
      })
      vim.api.nvim_set_hl(0, "SpellRare", {
        fg = "#ffa8a8",
        undercurl = true,
        sp = "#ffa8a8",
      })
      vim.api.nvim_set_hl(0, "SpellCap", {
        fg = "#ffb347",
        undercurl = true,
        sp = "#ffb347",
      })
      vim.api.nvim_set_hl(0, "SpellLocal", {
        fg = "#74c0fc",
        undercurl = true,
        sp = "#74c0fc",
      })
    end,
  })
end

-- Function to create theme switching commands for nightfox variants
local function setup_theme_commands()
  local variants = {
    Nord = "nordfox",
    Night = "nightfox",
    Day = "dayfox",
    Dawn = "dawnfox",
    Dusk = "duskfox",
    Terra = "terafox",
    Carbon = "carbonfox",
  }

  for suffix, scheme in pairs(variants) do
    vim.api.nvim_create_user_command("Fox" .. suffix, function()
      vim.b.manual_theme_change = true
      vim.cmd("colorscheme " .. scheme)
      vim.g.colors_name = scheme
    end, { desc = "Switch to " .. scheme .. " theme" })
  end
end

-- Function to create theme switching commands for tokyonight variants
local function setup_tokyonight_commands()
  local variants = {
    Storm = "tokyonight-storm",
    Night = "tokyonight-night",
    Moon = "tokyonight-moon",
    Day = "tokyonight-day",
  }

  for suffix, scheme in pairs(variants) do
    vim.api.nvim_create_user_command("Tokyo" .. suffix, function()
      vim.b.manual_theme_change = true
      vim.cmd("colorscheme " .. scheme)
      vim.g.colors_name = scheme
    end, { desc = "Switch to " .. scheme .. " theme" })
  end
end

return {
  -- Nightfox theme configuration
  {
    "EdenEast/nightfox.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      options = {
        transparent = false,
        terminal_colors = true,
        dim_inactive = false,
        styles = {
          comments = "italic",
          keywords = "bold",
          types = "italic,bold",
        },
      },
      palettes = {},
      specs = {},
      groups = {},
    },
    config = function(_, opts)
      local ok, nightfox = pcall(require, "nightfox")
      if not ok then
        return
      end

      nightfox.setup(opts)
      setup_spell_colors()
      setup_theme_commands()
    end,
  },

  -- Tokyonight theme configuration
  {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      style = "storm",
      transparent = false,
      terminal_colors = true,
      styles = {
        comments = { italic = true },
        keywords = { bold = true },
        functions = {},
        variables = {},
        sidebars = "dark",
        floats = "dark",
      },
      dim_inactive = false,
      lualine_bold = true,
    },
    config = function(_, opts)
      local ok, tokyonight = pcall(require, "tokyonight")
      if not ok then
        return
      end

      tokyonight.setup(opts)
      setup_tokyonight_commands()

      -- Set default theme on startup (tokyonight-storm)
      vim.schedule(function()
        vim.cmd("colorscheme tokyonight-storm")
        vim.g.colors_name = "tokyonight-storm"
      end)
    end,
  },

  -- LazyVim colorscheme configuration
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "tokyonight-storm",
    },
  },
}
