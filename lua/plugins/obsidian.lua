return {
  "obsidian-nvim/obsidian.nvim",
  version = "*", -- recommended, use latest release instead of latest commit
  lazy = true,
  event = {
    "BufReadPre " .. os.getenv("HOME") .. "/Dropbox/Notes/**.md",
    "BufNewFile " .. os.getenv("HOME") .. "/Dropbox/Notes/**.md",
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
        path = os.getenv("HOME") .. "/Dropbox/Notes",
      },
    },

    -- Guardar nuevas notas en la raíz del vault
    notes_subdir = ".",
    new_notes_location = "notes_subdir",

    -- Estilo de enlaces y auto-actualización al renombrar
    link = {
      style = "wiki",
      format = "shortest",
      auto_update = true,
    },

    daily_notes = {
      enabled = true,
      folder = "daily",
      date_format = "%Y-%m-%d",
      default_tags = { "daily-notes" },
      workdays_only = false,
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

    -- Completado de [[wikilinks]] vía blink.cmp
    completion = {
      blink = true,
      nvim_cmp = false,
      min_chars = 2,
      create_new = true,
    },

    picker = {
      name = "snacks.pick",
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
      folder = "assets/imgs",
      confirm_img_paste = true,
    },

    -- Solo añadimos keymaps que NO registra el plugin por defecto.
    -- El plugin ya configura: <CR>=smart_action, gf via includeexpr, ]o/[o=nav_link.
    callbacks = {
      enter_note = function(_, note)
        if not note or not note.bufnr then
          return
        end
        local buf = note.bufnr
        local map = function(lhs, rhs, desc)
          vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc })
        end

        map("<leader>or", vim.lsp.buf.references, "LSP referencias (Obsidian)")
        map("<leader>od", vim.lsp.buf.definition, "LSP definición (Obsidian)")
        map("<leader>ot", "<cmd>Obsidian toc<CR>", "Tabla de contenidos (Obsidian)")
      end,
    },

    templates = {
      folder = "templates",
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
