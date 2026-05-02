-- Fine-cmdline: Popup flotante centrado para cmdline
-- Searchbox: Popup para búsqueda de texto (/, ?)
-- Configuración optimizada: fine-cmdline para comandos, searchbox para búsqueda

return {
  -- Popup flotante centrado para comandos (:)
  {
    "VonHeikemen/fine-cmdline.nvim",
    enabled = true,
    dependencies = {
      "MunifTanjim/nui.nvim",
    },
    keys = {
      { ":", "<cmd>FineCmdline<CR>", desc = "Fine Cmdline", mode = "n" },
    },
    opts = {
      cmdline = {
        enable_keymaps = true,
        smart_history = true,
        prompt = " ",
      },
      popup = {
        position = {
          row = "50%",  -- Centro vertical
          col = "50%",  -- Centro horizontal
        },
        size = {
          width = "60%",
          height = 1,
        },
        border = {
          style = "rounded",
          text = {
            top = " Command ",
            top_align = "center",
          },
        },
        win_options = {
          winhighlight = "Normal:Normal,FloatBorder:FloatBorder",
        },
      },
      hooks = {
        before_mount = function(input)
          -- Limpiar antes de mostrar
        end,
        after_mount = function(input)
          -- Configurar filetype para syntax highlighting
          vim.api.nvim_buf_set_option(input.bufnr, "filetype", "vim")
        end,
        set_keymaps = function(imap, feedkeys)
          -- Solo configurar escape para cancelar
          imap('<C-c>', '<Esc>')
        end,
      },
    },
  },

  -- Popup flotante para búsqueda de texto (/ y ?)
  {
    "VonHeikemen/searchbox.nvim",
    enabled = true,
    dependencies = {
      "MunifTanjim/nui.nvim",
    },
    keys = {
      { "/", "<cmd>SearchBoxIncSearch<CR>", desc = "Search Forward", mode = "n" },
      { "?", "<cmd>SearchBoxIncSearch reverse=true<CR>", desc = "Search Backward", mode = "n" },
      { "<leader>sr", "<cmd>SearchBoxReplace<CR>", desc = "Search & Replace", mode = { "n", "v" } },
    },
    opts = {
      defaults = {
        reverse = false,
        exact = false,
        prompt = " ",
        modifier = "plain",
      },
      popup = {
        relative = "win",
        position = {
          row = "50%",  -- Centro vertical (igual que fine-cmdline)
          col = "50%",  -- Centro horizontal
        },
        size = {
          width = "60%",
          height = 1,
        },
        border = {
          style = "rounded",
          text = {
            top = " Search ",
            top_align = "center",
          },
        },
        win_options = {
          winhighlight = "Normal:Normal,FloatBorder:FloatBorder",
        },
      },
    },
  },
}
