local rutas = require("config.rutas")

return {
  "obsidian-nvim/obsidian.nvim",
  version = "*", -- recommended, use latest release instead of latest commit
  lazy = true,
  event = {
    "BufReadPre " .. rutas.boveda .. "/**.md",
    "BufNewFile " .. rutas.boveda .. "/**.md",
  },
  enabled = function()
    return not vim.g.disable_obsidian
  end,
  dependencies = {
    "nvim-lua/plenary.nvim",
  },
  cmd = { "Obsidian" },
  opts = {
    legacy_commands = false,

    workspaces = {
      {
        name = "Notes",
        path = rutas.boveda,
      },
    },

    -- En Windows las notas nuevas van a la bandeja; en Linux, a la raíz
    notes_subdir = rutas.es_windows and "00_Bandeja" or ".",

    -- No reescribir las propiedades de las notas al guardar
    frontmatter = { enabled = false },
    new_notes_location = "notes_subdir",

    -- Estilo de enlaces y auto-actualización al renombrar
    link = {
      style = "wiki",
      format = "shortest",
      auto_update = true,
    },

    daily_notes = {
      enabled = true,
      folder = rutas.es_windows and "00_Bandeja/Diario" or "daily",
      date_format = "%Y-%m-%d",
      default_tags = { "daily-notes" },
      workdays_only = false,
    },

    -- La nota la dibuja render-markdown. obsidian.nvim solo apaga su interfaz si ve
    -- render-markdown al arrancar, pero este carga después (con FileType), así que se
    -- dibujaban las dos capas. Comprobado el 2026-12-09: 140 marcas de Obsidian + 101 de render-markdown.
    ui = {
      enable = false,
      ignore_conceal_warn = true,
      update_debounce = 200,
    },

    footer = {
      enabled = true,
      separator = string.rep("─", 60),
      hl_group = "Comment",
    },

    -- Índice de la bóveda (%LOCALAPPDATA%\Temp\nvim\obsidian.nvim; se puede borrar y se rehace solo).
    -- Habilita en <leader>ca las acciones «menciones sin enlazar» (salientes y entrantes) y las
    -- notas aún no creadas en quick_switch. Sugerencias de enlace en gris: <leader>uh.
    -- No acelera el completado de [[ (medido el 2026-12-09: igual o un poco más lento).
    cache = { enabled = true },

    -- quick_switch también muestra las notas enlazadas que aún no existen, para crearlas
    quick_switch = { show_existing_only = false },

    -- El completado de [[wikilinks]] lo da el servidor obsidian-ls
    completion = {
      min_chars = 2,
      create_new = true,
    },

    picker = {
      name = "snacks.picker",
      note_mappings = {
        new = "<C-x>",
        insert_link = "<C-l>",
      },
      tag_mappings = {
        tag_note = "<C-x>",
        insert_tag = "<C-l>",
      },
    },

    attachments = {
      folder = rutas.es_windows and "90_Sistema/Adjuntos" or "assets/imgs",
      confirm_img_paste = true,
    },

    -- Solo añadimos keymaps que NO registra el plugin por defecto.
    -- El plugin ya configura: <CR>=smart_action, gf via includeexpr, ]o/[o=nav_link.
    callbacks = {
      -- Desde la versión actual, obsidian.nvim pasa solo la nota (antes también el cliente)
      enter_note = function(note)
        if not note or not note.bufnr then
          return
        end
        local buf = note.bufnr
        local map = function(lhs, rhs, desc)
          vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc })
        end

        -- Referencias y definición ya están en gr y gd; <leader>od abre la nota de hoy (keymaps.lua)
        map("<leader>ot", "<cmd>Obsidian toc<CR>", "Tabla de contenidos (Obsidian)")
      end,
    },

    templates = {
      folder = rutas.es_windows and "90_Sistema/Plantillas" or "templates",
      date_format = "%Y-%m-%d-%a",
      time_format = "%H:%M",
      substitutions = {},
      customizations = {
        daily = { notes_subdir = "daily" },
        research = { notes_subdir = "research" },
      },
    },
  },
}
