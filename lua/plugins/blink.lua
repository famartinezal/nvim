-- Lista en el mensaje los snippets que blink ofrece en el búfer actual (antes con LuaSnip).
local function probar_snippets()
  local ft = vim.bo.filetype
  local config = require("blink.cmp.config").sources.providers.snippets.opts or {}
  local registro = require("blink.cmp.sources.snippets.default.registry").new(config)
  local lista = {}
  for _, tipo in ipairs(vim.list_extend({ ft }, (config.extended_filetypes or {})[ft] or {})) do
    vim.list_extend(lista, registro:get_snippets_for_ft(tipo))
  end
  local lineas = { ("Snippets para %s: %d"):format(ft, #lista) }
  for _, s in ipairs(lista) do
    local prefijo = type(s.prefix) == "table" and table.concat(s.prefix, ", ") or tostring(s.prefix)
    lineas[#lineas + 1] = ("  %s — %s"):format(prefijo, s.description or "Sin descripción")
  end
  print(table.concat(lineas, "\n"))
end

return {
  "saghen/blink.cmp",
  -- Carga como en LazyVim (al entrar en modo inserción o en la línea de comandos).
  -- friendly-snippets ya lo agrega LazyVim; blink.compat no tenía fuentes que adaptar.
  init = function()
    vim.api.nvim_create_user_command("SnippetTest", probar_snippets, {
      desc = "Listar snippets disponibles para el tipo de archivo actual",
    })
  end,
  opts = {
    -- ✅ CONFIGURACIÓN CMDLINE: Sin "Property"
    cmdline = {
      enabled = true,
      sources = { "path", "cmdline" },
      -- NOTA: blink.cmp usa wildmenu nativo de vim para cmdline
      -- No soporta popup flotante personalizado como en insert mode
    },
    
    -- Copilot no va en el menú: sugiere en el texto (ver copilot.lua)
    sources = {
      min_keyword_length = 1,
      default = { "lsp", "path", "snippets", "buffer" },
      -- En el chat de CodeCompanion solo sus opciones: / comandos, # contexto, @ herramientas.
      -- Con "path" activo, al escribir "/" aparecían las carpetas de C:\ en vez de los comandos.
      -- Sin "buffer" en las cajas de IA: el menú de palabras salía al escribir cualquier cosa y
      -- Enter elegía una palabra en vez de hacer nueva línea. Así el menú sale solo con / # @.
      -- Copilot Chat tiene su propio completado (chat_autocomplete) y blink se apaga allí.
      per_filetype = {
        codecompanion = { "codecompanion", inherit_defaults = false },
        codecompanion_input = { "codecompanion", inherit_defaults = false },
        ["copilot-chat"] = { inherit_defaults = false },
      },
      providers = {
        -- ⚡ FUENTES BÁSICAS
        lsp = { 
          name = "LSP", 
          module = "blink.cmp.sources.lsp",
          score_offset = 60,
          async = true,
          timeout_ms = 250,
          max_items = 30,
          -- En R hay dos servidores (languageserver y el r_ls de R.nvim) que sugieren lo
          -- mismo: se deja una sola copia, la que dice el paquete ({base})
          transform_items = function(ctx, items)
            local palabra = ctx.get_keyword()
            local texto = require("blink.cmp.types").CompletionItemKind.Text
            local con_paquete = {}
            for _, it in ipairs(items) do
              if it.detail and it.detail ~= "" then
                con_paquete[it.label] = true
              end
            end
            local vistos, quedan = {}, {}
            for _, it in ipairs(items) do
              local repetido = vistos[it.label]
                or (con_paquete[it.label] and (it.detail or "") == "")
                -- La misma palabra que se está escribiendo no es una sugerencia
                or (it.kind == texto and it.label == palabra)
              if not repetido then
                vistos[it.label] = true
                quedan[#quedan + 1] = it
              end
            end
            return quedan
          end,
        },
        path = {
          name = "Path",
          module = "blink.cmp.sources.path",
          score_offset = 30,
          max_items = 12,
          transform_items = function(ctx, items)
            local linea = ctx.line:sub(1, ctx.cursor[2]):lower()
            local es_bibliografia = linea:find("#bibliography", 1, true)
              or linea:find("bibliography:", 1, true)
              or linea:find("\\addbibresource", 1, true)
            if not es_bibliografia then
              return items
            end

            return vim.tbl_filter(function(item)
              local datos = item.data or {}
              return datos.type == "directory" or (datos.path or ""):lower():match("%.bib$") ~= nil
            end, items)
          end,
          opts = { max_entries = 2000 },
        },
        snippets = { 
          name = "Snippets",
          module = "blink.cmp.sources.snippets",
          -- Debajo de las sugerencias del lenguaje, como en Positron
          score_offset = 40,
          min_keyword_length = 1,
          max_items = 12,
          -- Después de "os.", "df$" o "dplyr::" solo tiene sentido lo que ofrece el lenguaje
          should_show_items = function(ctx)
            local antes = ctx.line:sub(1, ctx.bounds.start_col - 1)
            return not (antes:find("[%.%$@]$") or antes:find("::$"))
          end,
          -- Lee friendly-snippets y la carpeta snippets\ de esta configuración.
          -- Quarto ofrece también los de Markdown, Python y R (antes lo hacía LuaSnip).
          opts = {
            extended_filetypes = {
              quarto = { "markdown", "python", "r" },
              rmd = { "r", "markdown" },
              tex = { "latex" },
            },
          },
        },
        buffer = {
          name = "Buffer",
          module = "blink.cmp.sources.buffer",
          score_offset = 20,
          min_keyword_length = 1,
          max_items = 8,
          async = true,
          opts = {
            max_sync_buffer_size = 8000,
            max_async_buffer_size = 60000,
            max_total_buffer_size = 150000,
            use_cache = true,
          },
        },
      },
      
    },
    
    -- ⌨️ KEYMAPS OPTIMIZADOS
    keymap = {
      preset = "default", -- Tab/S-Tab para navegar
      ["<C-space>"] = { "show", "show_documentation", "hide_documentation" },
      ["<C-e>"] = { "hide" },
      ["<CR>"] = { "accept", "fallback" },
      ["<Tab>"] = {
        function()
          return vim.lsp.inline_completion.get()
        end,
        "snippet_forward",
        "select_next",
        "fallback",
      },
      ["<C-y>"] = {
        "select_and_accept",
        function() return vim.lsp.inline_completion.get() end,
        "fallback",
      },
      ["<S-Tab>"] = { "snippet_backward", "select_prev", "fallback" },
      ["<Up>"] = { "select_prev", "fallback" },
      ["<Down>"] = { "select_next", "fallback" },
      ["<C-p>"] = { "select_prev", "fallback" },
      ["<C-n>"] = { "select_next", "fallback" },
      ["<C-u>"] = { "scroll_documentation_up", "fallback" },
      ["<C-d>"] = { "scroll_documentation_down", "fallback" },
    },
    
    -- 🎨 APARIENCIA MEJORADA
    appearance = {
      use_nvim_cmp_as_default = true,
      nerd_font_variant = "mono",
      kind_icons = {
        Text = "󰉿",
        Method = "󰆧",
        Function = "󰊕",
        Constructor = "",
        Field = "󰜢",
        Variable = "󰀫",
        Class = "󰠱",
        Interface = "",
        Module = "{}",
        Property = "·",
        Unit = "󰑭",
        Value = "󰎠",
        Enum = "",
        Keyword = "󰌋",
        Snippet = "⋯",
        Color = "󰏘",
        File = "󰈙",
        Reference = "󰈇",
        Folder = "󰉋",
        EnumMember = "",
        Constant = "󰏿",
        Struct = "󰙅",
        Event = "",
        Operator = "󰆕",
        TypeParameter = "",
      },
    },
    
    -- 🔧 COMPORTAMIENTO INTELIGENTE
    completion = {
      list = { selection = { preselect = true, auto_insert = false } },
      accept = { 
        auto_brackets = { enabled = true }, -- Auto-cerrar brackets
      },
      menu = {
        max_height = 12,
        border = "rounded",
        auto_show_delay_ms = 0,
        winhighlight = "Normal:BlinkCmpMenu,FloatBorder:BlinkCmpMenuBorder,CursorLine:BlinkCmpMenuSelection,Search:None",
        -- Mostrar documentación automáticamente
        auto_show = function(ctx) return ctx.mode ~= "cmdline" end,
        draw = {
          treesitter = { "lsp" },
          components = {
            -- Muestra de dónde viene cada sugerencia, como Positron: {base}, {dplyr}
            label_description = {
              width = { max = 30 },
              text = function(ctx)
                if ctx.label_description ~= "" then
                  return ctx.label_description
                end
                local d = ctx.item.detail or ""
                return (#d <= 30 and not d:find("\n")) and d or ""
              end,
            },
          },
          columns = {
            -- FIX: NO mostrar "kind" (solo kind_icon) para evitar "Property"
            { "kind_icon", gap = 1 },
            { "label", "label_description", gap = 1 },

          },
        }
      },
      documentation = {
        auto_show = true,
        auto_show_delay_ms = 150,
        window = {
          border = "rounded",
          winhighlight = "Normal:BlinkCmpDoc,FloatBorder:BlinkCmpDocBorder",
        }
      },
      ghost_text = {
        -- Copilot ya dibuja su propia sugerencia si está conectado a este buffer.
        enabled = function()
          return #vim.lsp.get_clients({ bufnr = 0, name = "copilot" }) == 0
        end,
        show_without_menu = false,
      },
    },
    
    -- 🎯 SIGNATURE HELP CONFIGURATION
    signature = {
      enabled = true,
      trigger = {
        blocked_trigger_characters = {},
        blocked_retrigger_characters = {},
        show_on_insert_on_trigger_character = true,
      },
      window = {
        border = "rounded",
        max_width = 64,
        max_height = 10,
        direction_priority = { "s", "n" },
        show_documentation = true,
        winhighlight = "Normal:BlinkCmpSignatureHelp,FloatBorder:BlinkCmpSignatureHelpBorder",
      }
    }
  },
}
