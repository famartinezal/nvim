-- Comprehensive Typst language support: syntax, LSP, formatting, snippets, and preview

return {
  -- Syntax highlighting and filetype detection
  {
    "kaarmu/typst.vim",
    ft = { "typst" },
    config = function()
      -- Enhanced filetype detection for .typ files
      vim.filetype.add({
        extension = {
          typ = "typst",
        },
        pattern = {
          [".*%.typ$"] = "typst",
        },
      })
    end,
  },

  -- Treesitter support for better syntax highlighting
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = { "typst" },
    },
  },

  -- LSP: tinymist (modern Typst language server) with comprehensive settings
  {
    "neovim/nvim-lspconfig",
    ft = { "typst" },
    opts = {
      servers = {
        tinymist = {
          offset_encoding = "utf-8",
          settings = {
            exportPdf = "never", -- el PDF se crea con F8; la vista previa (F7) no lo necesita
            formatterMode = "typstyle",
            semanticTokens = "enable",
            lint = { enabled = true, when = "onSave" },
          },
        },
      },
    },
  },

  -- Vista previa en el navegador: se actualiza al escribir, sigue el cursor y, con un clic
  -- en la página, lleva a la línea del texto. Se abre con F7 (config/documentos.lua).
  {
    "chomosuke/typst-preview.nvim",
    cmd = { "TypstPreview", "TypstPreviewToggle", "TypstPreviewStop", "TypstPreviewSyncCursor", "TypstPreviewUpdate" },
    ft = { "typst" },
    opts = function()
      -- El mismo tinymist que instala Mason, para no tener dos versiones
      local mason = vim.fn.glob(vim.fn.stdpath("data") .. "/mason/packages/tinymist/tinymist-*", true, true)[1]
      return { dependencies_bin = { tinymist = mason } }
    end,
    keys = {
      { "<leader>tp", "<cmd>TypstPreviewToggle<cr>", desc = "Typst: vista previa" },
    },
  },
}
