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
    -- VimTeX ya activa sus funciones por tipo de archivo; mantenerlo cargado evita
    -- perder el primer evento FileType y deja sus atajos disponibles para which-key.
    lazy = false,
    config = function()
      local visor_pdf = require("config.pdf_viewer")
      local sumatra = visor_pdf.executable()

      -- Configuraciones básicas
      vim.g.vimtex_view_method = sumatra and "general"
        or (vim.fn.executable("zathura") == 1 and "zathura" or "general")
      if sumatra then
        -- VimTeX busca 'SumatraPDF' y luego 'mupdf' en el PATH al abrir cada .tex, aunque el
        -- visor ya esté definido. Con la carpeta de Sumatra al inicio del PATH (solo dentro de
        -- Neovim) esa búsqueda acierta enseguida y se evitan dos búsquedas fallidas (~60 ms).
        local carpeta = vim.fs.dirname(sumatra)
        if not vim.env.PATH:lower():find(carpeta:lower(), 1, true) then
          vim.env.PATH = carpeta .. ";" .. vim.env.PATH
        end
        -- Sumatra usa SyncTeX para saltar desde el cursor de Neovim al PDF.
        vim.g.vimtex_view_general_viewer = sumatra
        vim.g.vimtex_view_general_options = "-reuse-instance -forward-search @tex @line @pdf"
      end
      vim.g.vimtex_view_automatic = 1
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
      local function configurar_mapeos(buf)
          if not vim.api.nvim_buf_is_valid(buf) then
            return
          end
          local tipo = vim.bo[buf].filetype
          if tipo ~= "tex" and tipo ~= "latex" then
            return
          end

          -- Mismo flujo que Typst y Quarto: F8 compila; F7 abre o sincroniza el PDF.
          vim.keymap.set({ "n", "i" }, "<F8>", "<cmd>VimtexCompile<cr>", {
            desc = "LaTeX: Compilar y actualizar el PDF",
            buffer = buf,
          })
          vim.keymap.set({ "n", "i" }, "<F7>", "<cmd>VimtexView<cr>", {
            desc = "LaTeX: Abrir o saltar al PDF (requiere SyncTeX)",
            buffer = buf,
          })

          -- Las acciones de documentos usan el mismo prefijo que Quarto y Typst.
          vim.keymap.set("n", "<leader>qk", "<cmd>VimtexCompile<cr>", {
            desc = "LaTeX: Compilar y actualizar el PDF (F8)",
            buffer = buf,
          })
          vim.keymap.set("n", "<leader>qv", "<cmd>VimtexView<cr>", {
            desc = "LaTeX: Abrir o saltar al PDF (requiere SyncTeX; F7)",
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
      end

      local grupo = vim.api.nvim_create_augroup("vimtex_mapeos_usuario", { clear = true })
      vim.api.nvim_create_autocmd("FileType", {
        group = grupo,
        pattern = { "tex", "latex" },
        callback = function(ev)
          local buf = ev.buf
          -- Correr al terminar FileType para que nuestros atajos prevalezcan
          -- sobre F7/F8 que VimTeX define durante la inicialización del búfer.
          vim.schedule(function()
            configurar_mapeos(buf)
          end)
        end,
      })
      -- VimTeX puede cargarse después del primer FileType del búfer inicial.
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(buf) then
          vim.schedule(function()
            configurar_mapeos(buf)
          end)
        end
      end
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
