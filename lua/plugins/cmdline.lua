-- Fine-cmdline: Popup flotante centrado para cmdline
-- Searchbox: Popup para búsqueda de texto (/, ?)
-- Configuración optimizada: fine-cmdline para comandos, searchbox para búsqueda

-- fine-cmdline solo completa con Tab, y blink no actúa en ventanas de tipo prompt.
-- Esto muestra las mismas sugerencias que daría Tab mientras se escribe, sin elegir
-- ninguna, y ajusta Enter, Esc y Ctrl+C para que la lista abierta no los bloquee.
local function sugerencias_al_escribir(buf)
  vim.bo[buf].completeopt = "menuone,noinsert,noselect"
  -- Con la lista abierta, Enter la cerraría sin ejecutar: primero se acepta lo escrito
  vim.keymap.set("i", "<CR>", function()
    return vim.fn.pumvisible() == 1 and "<C-y><CR>" or "<CR>"
  end, { buffer = buf, expr = true })
  -- Con la lista activa no se puede cerrar la ventana (E565): se cierra la lista primero
  for _, tecla in ipairs({ "<Esc>", "<C-c>" }) do
    vim.keymap.set("i", tecla, function()
      return (vim.fn.pumvisible() == 1 and "<C-e>" or "") .. "<Cmd>lua require('fine-cmdline').fn.close()<CR>"
    end, { buffer = buf, expr = true })
  end
  vim.api.nvim_create_autocmd({ "TextChangedI", "TextChangedP" }, {
    buffer = buf,
    callback = function(ev)
      -- Si el cambio viene de moverse por la lista con Tab, no se recalcula
      if ev.event == "TextChangedP" and vim.fn.complete_info({ "selected" }).selected ~= -1 then
        return
      end
      local linea = vim.api.nvim_get_current_line()
      local texto = linea:sub(#vim.fn.prompt_getprompt(buf) + 1)
      local palabra = texto:match("[^ ]+$")
      if not palabra then
        return
      end
      -- Se completa en el contexto del búfer de origen, como lo hace fine-cmdline con Tab
      local origen = vim.fn.bufnr("#")
      local ok, opciones = pcall(vim.api.nvim_buf_call, origen > 0 and origen or buf, function()
        return vim.fn.getcompletion(texto, "cmdline")
      end)
      if ok and #opciones > 0 then
        vim.fn.complete(#linea - #palabra + 1, opciones)
      end
    end,
  })
end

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
          sugerencias_al_escribir(input.bufnr)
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
      { "/", "<cmd>SearchBoxIncSearch<CR>", desc = "Buscar hacia adelante", mode = "n" },
      { "?", "<cmd>SearchBoxIncSearch reverse=true<CR>", desc = "Buscar hacia atrás", mode = "n" },
      { "<leader>sr", "<cmd>SearchBoxReplace<CR>", desc = "Buscar y reemplazar", mode = { "n", "v" } },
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
