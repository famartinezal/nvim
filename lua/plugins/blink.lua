return {
  "saghen/blink.cmp",
  lazy = false, -- ❗ CRÍTICO: No lazy para tener autocompletado siempre
  dependencies = { 
    "saghen/blink.compat",
    "rafamadriz/friendly-snippets", -- Snippets integrados
    "giuxtaposition/blink-cmp-copilot", -- Plugin correcto para integración Copilot
  },
  opts = {
    -- ✅ CONFIGURACIÓN CMDLINE: Sin "Property"
    cmdline = {
      enabled = true,
      sources = { "path", "cmdline" },
      -- NOTA: blink.cmp usa wildmenu nativo de vim para cmdline
      -- No soporta popup flotante personalizado como en insert mode
    },
    
    -- ✅ FUENTES SIMPLIFICADAS: Copilot + Básicas
    sources = {
      default = { "copilot", "lsp", "path", "snippets", "buffer" },
      -- Deshabilitado: opencode provider no configurado
      -- per_filetype = {
      --   opencode_ask = { inherit_defaults = false, "opencode" },
      -- },
      providers = {
        -- 🤖 COPILOT (Integración simplificada)
        copilot = {
          name = "copilot",
          module = "blink-cmp-copilot", 
          score_offset = 100,
          async = true,
        },
        
        -- ⚡ FUENTES BÁSICAS
        lsp = { 
          name = "LSP", 
          module = "blink.cmp.sources.lsp",
          score_offset = 60,
        },
        path = { 
          name = "Path",
          module = "blink.cmp.sources.path",
          score_offset = 30,
        },
        snippets = { 
          name = "Snippets",
          module = "blink.cmp.sources.snippets",
          score_offset = 85,
        },
        buffer = { 
          name = "Buffer",
          module = "blink.cmp.sources.buffer",
          score_offset = 20,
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
        "snippet_forward",
        "select_next",
        function()
          local ok, suggestion = pcall(require, "copilot.suggestion")
          if ok and suggestion.is_visible() then
            suggestion.accept()
            return true
          end
        end,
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
        Module = "",
        Property = "󰜢",
        Unit = "󰑭",
        Value = "󰎠",
        Enum = "",
        Keyword = "󰌋",
        Snippet = "",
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
        -- Copilot específico (con espacio para separar del texto)
        Copilot = " ",
      },
    },
    
    -- 🔧 COMPORTAMIENTO INTELIGENTE
    completion = {
      accept = { 
        auto_brackets = { enabled = true }, -- Auto-cerrar brackets
      },
      menu = {
        max_height = 20,
        border = "rounded",
        winhighlight = "Normal:BlinkCmpMenu,FloatBorder:BlinkCmpMenuBorder,CursorLine:BlinkCmpMenuSelection,Search:None",
        -- Mostrar documentación automáticamente
        auto_show = function(ctx) return ctx.mode ~= "cmdline" end,
        draw = {
          treesitter = { enabled = true }, -- Syntax highlighting en preview
          columns = {
            -- FIX: NO mostrar "kind" (solo kind_icon) para evitar "Property"
            { "kind_icon", gap = 1 },
            { "label", "label_description", gap = 1 },
            { "source_name" }
          },
        }
      },
      documentation = {
        auto_show = true,
        auto_show_delay_ms = 200,
        window = {
          border = "rounded",
          winhighlight = "Normal:BlinkCmpDoc,FloatBorder:BlinkCmpDocBorder",
        }
      },
      ghost_text = { enabled = true }, -- Vista previa inline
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
        winhighlight = "Normal:BlinkCmpSignatureHelp,FloatBorder:BlinkCmpSignatureHelpBorder",
      }
    }
  },
}
