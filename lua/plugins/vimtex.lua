return {
  -- Treesitter para mejorar el resaltado de sintaxis
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      opts.highlight = opts.highlight or {}
      -- Deshabilitar LaTeX parser temporalmente por problemas de ABI
      -- VimTeX proporciona excelente highlighting de LaTeX
      opts.highlight.disable = opts.highlight.disable or {}
      if type(opts.highlight.disable) == "table" then
        vim.list_extend(opts.highlight.disable, { "latex", "bibtex" })
      else
        opts.highlight.disable = { "latex", "bibtex" }
      end
      -- No auto-instalar parsers problemáticos
      opts.ignore_install = opts.ignore_install or {}
      if type(opts.ignore_install) == "table" then
        vim.list_extend(opts.ignore_install, { "latex", "bibtex" })
      else
        opts.ignore_install = { "latex", "bibtex" }
      end
    end,
  },

  -- VimTeX para manejar archivos LaTeX
  {
    "lervag/vimtex",
    ft = { "tex", "latex" }, -- Solo cargar en archivos LaTeX
    config = function()
      -- Configuraciones básicas
      vim.g.vimtex_view_method = vim.fn.executable("zathura") == 1 and "zathura" or "general"
      vim.g.vimtex_compiler_method = "latexmk"

      -- Configuración mínima para evitar conflictos
      vim.g.vimtex_disable_version_warning = 1
      vim.g.vimtex_complete_enabled = 0
      vim.g.vimtex_imaps_enabled = 0

      -- Deshabilitar solo mappings específicos problemáticos
      vim.g.vimtex_mappings_disable = {
        ["n"] = { "K" },
        ["i"] = { "<Tab>", "<S-Tab>" },
      }

      -- Configuración específica para archivos LaTeX
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "tex", "latex" },
        callback = function()
          local buf = vim.api.nvim_get_current_buf()

          -- Document actions use the same prefix as Quarto and Typst.
          vim.keymap.set("n", "<leader>qk", "<cmd>VimtexCompile<cr>", {
            desc = "LaTeX: Compilar y abrir PDF",
            buffer = buf,
          })
          vim.keymap.set("n", "<leader>qv", "<cmd>VimtexView<cr>", {
            desc = "LaTeX: Ver PDF",
            buffer = buf,
          })
          vim.keymap.set("n", "<leader>qA", "<cmd>VimtexStop<cr>", {
            desc = "LaTeX: Detener compilación",
            buffer = buf,
          })
          vim.keymap.set("n", "<leader>qT", "<cmd>VimtexTocToggle<cr>", {
            desc = "LaTeX: Tabla de contenido",
            buffer = buf,
          })
          vim.keymap.set("n", "<leader>qj", "<cmd>VimtexErrors<cr>", {
            desc = "LaTeX: Errores de compilación",
            buffer = buf,
          })
          vim.keymap.set("n", "<leader>qD", "<cmd>VimtexClean<cr>", {
            desc = "LaTeX: Limpiar archivos auxiliares",
            buffer = buf,
          })

          -- Text objects sin conflictos
          vim.keymap.set("x", "ie", "<plug>(vimtex-ie)", {
            desc = "LaTeX: Environment text object",
            buffer = buf,
          })
          vim.keymap.set("x", "ae", "<plug>(vimtex-ae)", {
            desc = "LaTeX: Around environment",
            buffer = buf,
          })
          vim.keymap.set("x", "i$", "<plug>(vimtex-i$)", {
            desc = "LaTeX: Inside math",
            buffer = buf,
          })
          vim.keymap.set("x", "a$", "<plug>(vimtex-a$)", {
            desc = "LaTeX: Around math",
            buffer = buf,
          })

          -- Motion commands
          vim.keymap.set("n", "]]", "<plug>(vimtex-]])", {
            desc = "LaTeX: Next section",
            buffer = buf,
          })
          vim.keymap.set("n", "[[", "<plug>(vimtex-[[)", {
            desc = "LaTeX: Previous section",
            buffer = buf,
          })
        end,
      })
    end,
  },

  -- Configuración de LSP para LaTeX con texlab
  {
    "neovim/nvim-lspconfig",
    optional = true,
    opts = {
      servers = {
        texlab = {
          settings = {
            texlab = {
              build = {
                executable = "latexmk",
                args = { "-pdf", "-interaction=nonstopmode", "-synctex=1", "%f" },
                onSave = true,
              },
              forwardSearch = {
                executable = "zathura",
                args = { "--synctex-forward", "%l:1:%f", "%p" },
              },
            },
          },
        },
      },
    },
  },
}
