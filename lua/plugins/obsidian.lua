return {
  "obsidian-nvim/obsidian.nvim",
  version = "*", -- recommended, use latest release instead of latest commit
  lazy = true,
  event = {
    "BufReadPre " .. os.getenv("HOME") .. "/Dropbox/Notes/**.md",
    "BufNewFile " .. os.getenv("HOME") .. "/Dropbox/Notes/**.md",
  },
  enabled = function()
    -- Disable Obsidian when running from Oil Simple (to avoid path issues in Zed context)
    return not vim.g.disable_obsidian
  end,
  dependencies = {
    -- Required.
    "nvim-lua/plenary.nvim",
  },
  cmd = { "Obsidian" },
  opts = {
    legacy_commands = false,
    workspaces = {
      {
        name = "Notes", -- Name of the workspace
        path = os.getenv("HOME") .. "/Dropbox/Notes", -- Path to the notes directory
      },
    },

    -- Guardar nuevas notas siempre en la raíz del vault (o subcarpeta especificada)
    notes_subdir = ".", -- "." = raíz de Notes
    new_notes_location = "notes_subdir",

    -- Configuración de notas diarias (opcional)
    daily_notes = {
      folder = "daily", -- Carpeta para notas diarias
      date_format = "%Y-%m-%d",
      template = nil, -- Usar template si existe en templates/daily.md
    },

    ui = {
      enable = true,
      ignore_conceal_warn = true,
      update_debounce = 200,
    },

    footer = {
      enabled = true,
      separator = string.rep("─", 60),
      hl_group = "Comment",
    },

    completion = {
      nvim_cmp = true,
    },
    picker = {
      -- Set your preferred picker. Can be one of 'telescope.nvim', 'fzf-lua', 'mini.pick' or 'snacks.pick'.
      name = "snacks.pick",
    },

    attachments = {
      img_folder = "assets/imgs",
      confirm_img_paste = true,
    },

    -- Optional, define your own callbacks to further customize behavior.
    callbacks = {
      -- Runs anytime you enter the buffer for a note.
      enter_note = function(_, note)
        if not note or not note.bufnr then
          return
        end

        local obsidian = require("obsidian")

        -- Navegación rápida de enlaces
        vim.keymap.set("n", "gf", function()
          return obsidian.util.gf_passthrough()
        end, { buffer = note.bufnr, expr = true, desc = "Obsidian follow link" })

        -- Checkbox inline
        vim.keymap.set("n", "<leader>ch", function()
          return obsidian.util.toggle_checkbox()
        end, { buffer = note.bufnr, desc = "Toggle checkbox" })

        -- Acción inteligente según contexto
        vim.keymap.set("n", "<cr>", function()
          return obsidian.util.smart_action()
        end, { buffer = note.bufnr, expr = true, desc = "Obsidian smart action" })

        -- LSP enriquecido (usa Marksman o LSP configurado)
        vim.keymap.set("n", "<leader>or", vim.lsp.buf.references, { buffer = note.bufnr, desc = "LSP referencias (Obsidian)" })
        vim.keymap.set("n", "<leader>od", vim.lsp.buf.definition, { buffer = note.bufnr, desc = "LSP definición (Obsidian)" })
        vim.keymap.set("n", "<leader>ot", "<cmd>Obsidian toc<CR>", { buffer = note.bufnr, desc = "Tabla de contenidos (Obsidian)" })
      end,
    },

    -- Settings for templates
    templates = {
      folder = "templates", -- Subdirectory for templates
      date_format = "%Y-%m-%d-%a", -- Date format for templates
      time_format = "%H:%M", -- Time format for templates
      substitutions = {},
      customizations = {
        daily = {
          notes_subdir = "daily",
        },
        research = {
          notes_subdir = "research",
        },
      },
    },
  },
}
