-- Centralized formatting configuration with conform.nvim
-- Optimized for your specific language requirements and existing setup

return {
  "stevearc/conform.nvim",
  event = { "BufReadPre", "BufNewFile" },
  cmd = { "ConformInfo" },
  -- Nota: <leader>qx (formatear un bloque de Quarto con otter) se gestiona en quarto.lua
  opts = {
    -- LazyVim ya formatea al guardar; aquí solo se fijan el tiempo y el respaldo
    default_format_opts = {
      timeout_ms = 3000,
      lsp_format = "fallback",
    },
    formatters_by_ft = {
      -- Lua (para tu config de Neovim)
      lua = { "stylua" },

      -- Python: SOLO ruff format (estrategia híbrida)
      python = { "ruff_format" },

      -- JavaScript/TypeScript
      javascript = { "prettierd", stop_after_first = true },
      typescript = { "prettierd", stop_after_first = true },
      javascriptreact = { "prettierd", stop_after_first = true },
      typescriptreact = { "prettierd", stop_after_first = true },

      -- Markdown y documentación
      markdown = { "prettierd", stop_after_first = true },

      -- Shell scripts
      sh = { "shfmt" },
      bash = { "shfmt" },
      zsh = { "shfmt" },

      -- XML y formatos relacionados
      xml = { "xmllint", "prettierd", stop_after_first = true },
      xsd = { "xmllint", "prettierd", stop_after_first = true },
      xsl = { "xmllint", "prettierd", stop_after_first = true },
      xslt = { "xmllint", "prettierd", stop_after_first = true },
      wsdl = { "xmllint", "prettierd", stop_after_first = true },

      -- Lenguajes de programación principales
      r = { "styler" },
      rmd = { "styler" }, -- R Markdown
      rnw = { "styler" }, -- R noweb (Sweave)
      rust = { "rustfmt" },

      -- Datos y configuración
      json = { "prettierd", stop_after_first = true },
      jsonc = { "prettierd", stop_after_first = true },
      yaml = { "prettierd", stop_after_first = true },
      yml = { "prettierd", stop_after_first = true },
      toml = { "taplo" },

      -- Web y estilos
      css = { "prettierd", stop_after_first = true },
      scss = { "prettierd", stop_after_first = true },
      sass = { "prettierd", stop_after_first = true },
      less = { "prettierd", stop_after_first = true },
      html = { "prettierd", stop_after_first = true },

      -- LaTeX y documentos científicos
      tex = { "latexindent" },

      -- Formatos de datos científicos
      csv = { "prettierd", stop_after_first = true },
      tsv = { "prettierd", stop_after_first = true },

      -- Quarto no se formatea: prettierd lo excluye en su condición (abajo)

      -- Configuraciones y deployment
      dockerfile = { "prettierd", stop_after_first = true },
      sql = { "prettierd", stop_after_first = true },
    },

    formatters = {
      prettierd = {
        options = { ext_parsers = {} },
        timeout = 15000,
        condition = function(ctx)
          local excluded_filetypes = { "qmd", "quarto", "rmd", "rnw" }
          if vim.tbl_contains(excluded_filetypes, ctx.filetype) then
            return false
          end
          local filename = ctx.filename or ""
          local excluded_extensions = { "%.qmd$", "%.rmd$", "%.rnw$" }
          for _, pattern in ipairs(excluded_extensions) do
            if filename:match(pattern) then return false end
          end
          return true
        end,
      },

      -- XML formatting con xmllint (sistema)
      xmllint = {
        command = "xmllint",
        args = { "--format", "--recover", "-" },
        stdin = true,
      },

      -- Shell formatting
      shfmt = { prepend_args = { "-i", "2", "-ci", "-bn" } },

      -- Python con Ruff (usa los defaults de conform: --force-exclude, etc.)
      ruff_format = {
        timeout = 10000,
      },

      -- LaTeX con latexindent
      latexindent = { prepend_args = { "-l", "-m" } },

      -- R formatter con styler
      styler = {
        command = "R",
        args = {
          "--slave", "--no-restore", "--no-save", "-e",
          'con <- file("stdin"); styler::style_text(readLines(con)); close(con)',
        },
        stdin = true,
        timeout = 30000,
        condition = (function()
          local cached = nil
          return function()
            if cached == nil then
              local handle = io.popen("R --slave -e \"cat(ifelse(require(styler, quietly=TRUE), 'yes', 'no'))\" 2>/dev/null")
              local result = handle and handle:read("*a") or ""
              if handle then handle:close() end
              cached = result:match("yes") ~= nil
            end
            return cached
          end
        end)(),
      },
    },
  },
}
