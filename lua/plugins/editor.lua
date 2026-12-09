return {
  {
    "rmagatti/goto-preview",
    lazy = true,
    config = true,
    keys = {
      { "gpd", "<cmd>lua require('goto-preview').goto_preview_definition()<CR>", desc = "Vista previa de la definición" },
      { "gpD", "<cmd>lua require('goto-preview').goto_preview_declaration()<CR>", desc = "Vista previa de la declaración" },
      { "gpi", "<cmd>lua require('goto-preview').goto_preview_implementation()<CR>", desc = "Vista previa de la implementación" },
      { "gpy", "<cmd>lua require('goto-preview').goto_preview_type_definition()<CR>", desc = "Vista previa de la definición del tipo" },
      { "gpr", "<cmd>lua require('goto-preview').goto_preview_references()<CR>", desc = "Vista previa de las referencias" },
      { "gP", "<cmd>lua require('goto-preview').close_all_win()<CR>", desc = "Cerrar todas las vistas previas" },
    },
  },
  {
    "nvim-mini/mini.hipatterns",
    event = "BufReadPre",
    opts = {
      highlighters = {
        hsl_color = {
          pattern = "hsl%(%d+,? %d+,? %d+%)",
          group = function(_, match)
            local h, s, l = match:match("hsl%((%d+),? (%d+),? (%d+)%)")
            h, s, l = tonumber(h) / 360, tonumber(s) / 100, tonumber(l) / 100
            
            local function hue_to_rgb(p, q, t)
              if t < 0 then t = t + 1 end
              if t > 1 then t = t - 1 end
              if t < 1/6 then return p + (q - p) * 6 * t end
              if t < 1/2 then return q end
              if t < 2/3 then return p + (q - p) * (2/3 - t) * 6 end
              return p
            end
            
            local r, g, b
            if s == 0 then
              r, g, b = l, l, l
            else
              local q = l < 0.5 and l * (1 + s) or l + s - l * s
              local p = 2 * l - q
              r = hue_to_rgb(p, q, h + 1/3)
              g = hue_to_rgb(p, q, h)
              b = hue_to_rgb(p, q, h - 1/3)
            end
            
            local hex_color = string.format("#%02x%02x%02x", 
              math.floor(r * 255 + 0.5), 
              math.floor(g * 255 + 0.5), 
              math.floor(b * 255 + 0.5))
            return MiniHipatterns.compute_hex_color_group(hex_color, "bg")
          end,
        },
      },
    },
  },
}
