return {
  {
    "folke/trouble.nvim",
    opts = { use_diagnostic_signs = true },
  },
  {
    "stevearc/aerial.nvim",
    event = "VeryLazy",
    cmd = { "AerialToggle", "AerialOpen", "AerialClose", "AerialNavToggle", "AerialNext", "AerialPrev" },
    keys = {
      { "<leader>sX", "<cmd>AerialToggle<cr>", desc = "Mostrar u ocultar el índice de símbolos" },
      { "<leader>sO", "<cmd>AerialNavToggle<cr>", desc = "Navegar por los símbolos (flotante)" },
      { "<leader>sN", "<cmd>AerialNext<cr>", desc = "Símbolo siguiente" },
      { "<leader>sP", "<cmd>AerialPrev<cr>", desc = "Símbolo anterior" },
      { "<leader>sF", "<cmd>lua require('aerial').focus()<cr>", desc = "Ir a la ventana de símbolos" },
    },
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "nvim-tree/nvim-web-devicons",
    },
    id = "aerial.nvim",
    config = function()
      require("aerial").setup({
        -- 🚀 BACKENDS: Optimizado para flujo completo de trabajo
        backends = {
          "treesitter", -- Primario: máxima compatibilidad
          "lsp", -- Fallback inteligente con LSP
          "markdown", -- Documentación
          "asciidoc", -- Documentación técnica
          "man", -- Manual pages
        },

        -- 📐 LAYOUT: Ventana lateral adaptativa y estable
        layout = {
          max_width = { 60, 0.3 }, -- Más espacio para símbolos complejos
          width = nil, -- Auto-ajuste inteligente
          min_width = 30, -- Mínimo funcional
          placement = "edge", -- Ventana lateral fija
          default_direction = "right",
          resize_to_content = true, -- Adapta contenido automáticamente
          preserve_equality = false, -- No interferir con otros splits
        },

        -- 🎨 GUÍAS VISUALES mejoradas para jerarquías complejas
        show_guides = true,
        guides = {
          mid_item = "├─ ",
          last_item = "└─ ",
          nested_top = "│  ",
          whitespace = "   ",
        },

        -- 📋 FILTROS: Completo para todos los lenguajes y casos de uso
        filter_kind = {
          -- Programación general
          "Array",
          "Boolean",
          "Class",
          "Constant",
          "Constructor",
          "Enum",
          "Event",
          "Field",
          "File",
          "Function",
          "Interface",
          "Key",
          "Method",
          "Module",
          "Namespace",
          "Null",
          "Number",
          "Object",
          "Operator",
          "Package",
          "Property",
          "String",
          "Struct",
          "TypeParameter",
          "Variable",
          -- Documentación y markup
          "Heading",
          "Title",
          "Section",
          -- Configuración y datos
          "EnumMember",
          "Snippet",
        },

        -- 🎯 CONFIGURACIÓN ESPECÍFICA POR TIPO DE ARCHIVO
        treesitter = {
          -- Markdown mejorado
          ["markdown"] = {
            query = [[
              (atx_heading (atx_h1_marker) heading_content: (inline) @name) @type
              (atx_heading (atx_h2_marker) heading_content: (inline) @name) @type  
              (atx_heading (atx_h3_marker) heading_content: (inline) @name) @type
              (atx_heading (atx_h4_marker) heading_content: (inline) @name) @type
              (atx_heading (atx_h5_marker) heading_content: (inline) @name) @type
              (atx_heading (atx_h6_marker) heading_content: (inline) @name) @type
              (setext_heading heading_content: (paragraph) @name) @type
              (fenced_code_block (info_string (language) @name) @type)
              (thematic_break) @type
            ]],
          },
          -- JSON estructurado
          ["json"] = {
            query = [[
              (object (pair key: (string (string_content) @name))) @type
              (array (object (pair key: (string (string_content) @name)))) @type
            ]],
          },
          -- YAML estructurado
          ["yaml"] = {
            query = [[
              (block_mapping_pair key: (flow_node (plain_scalar) @name)) @type
              (block_mapping_pair key: (flow_node (double_quote_scalar) @name)) @type
              (block_mapping_pair key: (flow_node (single_quote_scalar) @name)) @type
            ]],
          },
        },

        -- ⌨️ KEYMAPS: Navegación avanzada para flujo completo
        keymaps = {
          -- Navegación básica
          ["<CR>"] = "actions.jump",
          ["<2-LeftMouse>"] = "actions.jump",
          ["o"] = "actions.jump",
          ["<Tab>"] = "actions.jump",

          -- Splits y ventanas
          ["<C-v>"] = "actions.jump_vsplit",
          ["<C-s>"] = "actions.jump_split",
          ["<C-t>"] = "actions.jump_tabnew",

          -- Cerrar
          ["q"] = "actions.close",
          ["<Esc>"] = "actions.close",
          ["<C-c>"] = "actions.close",

          -- Navegación vertical
          ["j"] = "actions.down",
          ["k"] = "actions.up",
          ["<Down>"] = "actions.down",
          ["<Up>"] = "actions.up",
          ["gg"] = "actions.top",
          ["G"] = "actions.bottom",

          -- Navegación por niveles
          ["{"] = "actions.prev",
          ["}"] = "actions.next",
          ["[["] = "actions.prev_up",
          ["]]"] = "actions.next_up",
          ["<C-k>"] = "actions.prev_up",
          ["<C-j>"] = "actions.next_up",

          -- Árboles y plegado
          ["za"] = "actions.tree_toggle",
          ["zR"] = "actions.tree_open_all",
          ["zM"] = "actions.tree_close_all",
          ["l"] = "actions.tree_open",
          ["h"] = "actions.tree_close",
          ["<Right>"] = "actions.tree_open",
          ["<Left>"] = "actions.tree_close",

          -- Utilidades
          ["?"] = "actions.show_help",
          ["<C-r>"] = "actions.refresh",
        },

        -- 🚫 GESTIÓN DE FOLDS: Deshabilitado para evitar conflictos
        manage_folds = false,
        link_folds_to_tree = false,
        link_tree_to_folds = false,

        -- 🔄 COMPORTAMIENTO AUTOMÁTICO: Deshabilitado para evitar errores de startup
        open_automatic = false, -- FIXED: Evitar invalid window ID error al inicio
        -- Tip: Usa <leader>so para abrir manualmente cuando necesites el outline

        -- 🧭 NAVEGACIÓN FLOTANTE: Optimizada para flujo completo
        nav = {
          border = "rounded",
          max_width = 0.9, -- Máximo espacio para símbolos largos
          min_width = 0.4, -- Mínimo funcional
          max_height = 0.9, -- Máximo espacio vertical
          min_height = 0.4, -- Mínimo funcional
          preview = true, -- Vista previa habilitada
          autojump = false, -- Control manual

          -- Keymaps específicos para navegación flotante
          keymaps = {
            -- Navegación y selección
            ["<CR>"] = "actions.jump",
            ["o"] = "actions.jump",
            ["<Tab>"] = "actions.jump",
            ["<2-LeftMouse>"] = "actions.jump",

            -- Splits desde flotante
            ["<C-v>"] = "actions.jump_vsplit",
            ["<C-s>"] = "actions.jump_split",
            ["<C-t>"] = "actions.jump_tabnew",

            -- Cerrar flotante
            ["<Esc>"] = "actions.close",
            ["q"] = "actions.close",
            ["<C-c>"] = "actions.close",

            -- Navegación en flotante (SUBVENTANAS)
            ["j"] = "actions.down",
            ["k"] = "actions.up",
            ["<Down>"] = "actions.down",
            ["<Up>"] = "actions.up",
            ["<C-d>"] = "actions.scroll_preview_down",
            ["<C-u>"] = "actions.scroll_preview_up",
            ["<PageDown>"] = "actions.scroll_preview_down",
            ["<PageUp>"] = "actions.scroll_preview_up",

            -- Navegación por niveles en flotante
            ["{"] = "actions.prev",
            ["}"] = "actions.next",
            ["[["] = "actions.prev_up",
            ["]]"] = "actions.next_up",

            -- Control de preview
            ["<C-p>"] = function()
              local aerial = require("aerial")
              local config = aerial.config
              config.nav.preview = not config.nav.preview
              vim.notify("Vista previa " .. (config.nav.preview and "activada" or "desactivada"))
            end,

            -- Filtros dinámicos
            ["f"] = function()
              vim.ui.input({ prompt = "Filter symbols: " }, function(input)
                if input then
                  require("aerial").filter_symbol(input)
                end
              end)
            end,
            ["F"] = function()
              require("aerial").filter_symbol("") -- Limpiar filtro
            end,
          },
        },

        -- ⚙️ COMPORTAMIENTO: Optimizado para productividad
        close_behavior = "auto",
        post_jump_cmd = "normal! zz", -- Centrar tras salto
        close_on_select = false, -- Mantener abierto para navegación rápida

        -- 🎯 HIGHLIGHT: Visibilidad mejorada
        highlight_mode = "full_width",
        highlight_closest = true,
        highlight_on_hover = true, -- Hover habilitado para mejor UX
        highlight_on_jump = 300, -- Highlight temporal tras salto

        -- 🔍 ICONS: Completos para todos los tipos
        icons = {
          -- Documentación
          String = "󰉾 ", -- Headers/strings
          Heading = " ", -- Títulos específicos
          Title = "󰉫 ", -- Títulos principales
          Section = "󰌪 ", -- Secciones

          -- Programación
          Function = "󰊕 ",
          Method = "󰆧 ",
          Class = "󰠱 ",
          Interface = " ",
          Module = " ",
          Namespace = "󰌗 ",
          Package = " ",

          -- Datos y estructuras
          Constant = "󰏿 ",
          Variable = "󰀫 ",
          Field = "󰜢 ",
          Property = "󰜢 ",
          Enum = " ",
          EnumMember = " ",
          Struct = "󰙅 ",

          -- Tipos y constructores
          Constructor = " ",
          TypeParameter = "󰊄 ",
          Object = "󰅩 ",
          Array = "󰅪 ",
          Boolean = " ",
          Number = "󰎠 ",
          Key = "󰌋 ",
          Null = "󰟢 ",
          Event = " ",
          Operator = "󰆕 ",
          File = "󰈙 ",
          Snippet = " ",
        },

        -- 🎨 PERSONALIZACIÓN VISUAL
        on_attach = function(bufnr)
          -- Configurar highlights personalizados
          vim.api.nvim_set_hl(0, "AerialLine", { link = "CursorLine" })
          vim.api.nvim_set_hl(0, "AerialGuide", { link = "Comment" })

          -- Keymaps buffer-local adicionales
          local opts = { buffer = bufnr, silent = true }
          vim.keymap.set("n", "<C-j>", "<cmd>AerialNext<cr>", opts)
          vim.keymap.set("n", "<C-k>", "<cmd>AerialPrev<cr>", opts)
        end,

        -- 🚀 PERFORMANCE: Optimizaciones
        lazy_load = true,
        update_events = "TextChanged,InsertLeave",

        -- 🔧 OPCIONES AVANZADAS
        nerd_font = "auto",
        on_first_symbols = nil,
      })

      -- otter-ls (Quarto y .ipynb) responde bien los símbolos, pero su request() devuelve nil
      -- en vez de true, y aerial lo toma como fallo: «Error requesting document symbols»
      -- (2026-12-13, otter 0c8ee9b). Aerial no usa otter; los títulos salen de treesitter.
      local lsp_util = require("aerial.backends.lsp.util")
      local soporta = lsp_util.client_supports_symbols
      lsp_util.client_supports_symbols = function(client)
        if client.name:match("^otter%-ls") then
          return false
        end
        return soporta(client)
      end

      -- La vista flotante (<leader>sO) tiene tres columnas. En ventanas angostas (p. ej. 43
      -- columnas en Herdr) la del centro ocupaba el 90 % y a las laterales les quedaba ancho
      -- 0: «Invalid 'width': expected positive Integer» (2026-12-12). Al abrir, el centro
      -- deja al menos 6 columnas a cada lado; si no caben, se abre la lista normal.
      local nav = require("aerial.nav_view")
      local abrir = nav.open
      nav.open = function(...)
        -- Se lee al abrir: aerial rehace su configuración la primera vez que se usa
        local cfg = require("aerial.config").nav
        cfg._max_original = cfg._max_original or cfg.max_width
        cfg._min_original = cfg._min_original or cfg.min_width
        local max_original, min_original = cfg._max_original, cfg._min_original
        local total = vim.o.columns
        local cabe = total - 2 * (6 + 2) -- 6 columnas y 2 de borde por lado
        if cabe < 10 then
          return require("aerial").toggle({ focus = true })
        end
        cfg.max_width = math.min(max_original, cabe / total)
        cfg.min_width = math.min(min_original, cfg.max_width)
        return abrir(...)
      end
    end,
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      inlay_hints = { enabled = false },
      codelens = { enabled = false },
      servers = {
        ["*"] = {
          keys = {
            { "<leader>cc", false, mode = { "n", "x" } },
            { "<leader>cC", false, mode = "n" },
          },
        },
        lua_ls = {
          offset_encoding = "utf-8",
          -- La configuración de biblioteca se maneja automáticamente por lazydev.nvim
          settings = {
            Lua = {
              completion = {
                callSnippet = "Replace",
                enable = true,
                keywordSnippet = "Replace",
              },
              diagnostics = {
                -- Reducimos los globals ya que lazydev.nvim maneja la mayoría
                globals = { "vim" },
                enable = true,
                groupSeverity = {
                  strong = "Warning",
                  strict = "Warning",
                },
                groupFileStatus = {
                  ["ambiguity"] = "Opened",
                  ["await"] = "Opened",
                  ["codestyle"] = "None",
                  ["duplicate"] = "Opened",
                  ["global"] = "Opened",
                  ["luadoc"] = "Opened",
                  ["redefined"] = "Opened",
                  ["strict"] = "Opened",
                  ["strong"] = "Opened",
                  ["type-check"] = "Opened",
                  ["unbalanced"] = "Opened",
                  ["unused"] = "Opened",
                },
              },
              workspace = {
                checkThirdParty = false,
                maxPreload = 100000,
                preloadFileSize = 10000,
              },
              telemetry = {
                enable = false,
              },
              hint = {
                enable = true,
                arrayIndex = "Disable", -- Don't show [1], [2] for arrays
                await = true,
                paramName = "Disable", -- Don't show parameter names
                paramType = true,
                semicolon = "Disable",
                setType = false,
              },
              -- Configuraciones específicas para hover y documentación
              hover = {
                enable = true,
                viewNumber = true,
                viewString = true,
                viewStringMax = 1000,
              },
              semantic = {
                enable = true,
                variable = true,
                annotation = true,
                keyword = false,
              },
              signatureHelp = {
                enable = true,
              },
              IntelliSense = {
                traceLocalSet = true,
                traceReturn = true,
                traceBeSetted = true,
                traceFieldInject = true,
              },
            },
          },
        },
      },
    },
  },
}
