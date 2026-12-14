-- Estela animada del cursor (smear-cursor.nvim). Ajustada el 2026-12-13:
-- - Color Tokyo Night (azul de acento, el mismo de Herdr), antes naranja de otro tema.
-- - Animación «rápida» que recomienda el autor: la estela tapa menos tiempo el texto
--   (Neovim no puede dibujarla encima de las letras y deja una sombra mientras se mueve).
-- - No se dibuja sobre el destino: el carácter bajo el cursor se lee siempre.
-- - Apagada en el tablero, los buscadores y las ventanas de Lazy y Mason.
-- - <leader>uE la enciende o apaga (también :SmearCursorToggle).
-- Tu fuente (JetBrainsMono Nerd Font) no trae los «Symbols for Legacy Computing», por eso
-- legacy_computing_symbols_support queda en false.
return {
  "sphamba/smear-cursor.nvim",
  event = "VeryLazy",
  opts = {
    cursor_color = "#7aa2f7", -- Tokyo Night: azul de acento

    -- Animación rápida (valores del README del autor, sección «Faster smear")
    stiffness = 0.8,
    trailing_stiffness = 0.6,
    stiffness_insert_mode = 0.7,
    trailing_stiffness_insert_mode = 0.7,
    damping = 0.95,
    damping_insert_mode = 0.95,
    distance_stop_animating = 0.5,

    -- El cursor real se oculta durante la animación y la estela no tapa el destino
    hide_target_hack = true,
    never_draw_over_target = true,

    -- Sin estela al cambiar de ventana o búfer (en Herdr cambias mucho de panel)
    smear_between_buffers = false,
    smear_between_neighbor_lines = true,
    scroll_buffer_space = true,
    smear_insert_mode = true,

    legacy_computing_symbols_support = false,

    filetypes_disabled = {
      "snacks_dashboard",
      "snacks_picker_input",
      "snacks_picker_list",
      "lazy",
      "mason",
    },
  },
  config = function(_, opts)
    local smear = require("smear_cursor")
    smear.setup(opts)
    if Snacks and Snacks.toggle then
      Snacks.toggle({
        name = "estela del cursor",
        get = function()
          return smear.enabled
        end,
        set = function(estado)
          smear.enabled = estado
        end,
      }):map("<leader>uE")
    end
  end,
}
