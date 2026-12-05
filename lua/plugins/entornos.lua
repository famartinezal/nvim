-- Entorno de R o Python que usa el archivo, en la línea de estado (config/entornos.lua)
return {
  "nvim-lualine/lualine.nvim",
  optional = true,
  opts = function(_, opts)
    opts.sections = opts.sections or {}
    opts.sections.lualine_x = opts.sections.lualine_x or {}
    table.insert(opts.sections.lualine_x, 1, {
      function()
        return require("config.entornos").estado()
      end,
      on_click = function()
        require("config.entornos").elegir()
      end,
    })
  end,
}
