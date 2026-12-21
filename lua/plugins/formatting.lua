-- Centralized formatting configuration with conform.nvim
-- Optimized for your specific language requirements and existing setup

return {
  "stevearc/conform.nvim",
  event = { "BufReadPre", "BufNewFile" },
  cmd = { "ConformInfo" },
  keys = {
    { "<leader>cF", function()
      if vim.tbl_contains({ "quarto", "rmd" }, vim.bo.filetype) then
        return require("config.formato_bloques").formatear()
      end
      require("conform").format({ formatters = { "injected" }, timeout_ms = 3000 })
    end, mode = { "n", "x" }, desc = "Dar formato a los bloques de código (Quarto, Markdown)" },
  },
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

      -- R: Air, el mismo formateador que usa Positron al guardar (formatea en milisegundos).
      -- Sin respaldo en el servidor de R: formatear por LSP tardaba más de 3 s, congelaba
      -- Neovim al guardar y terminaba en «[LSP][r_language_server] time out» (2026-12-14).
      -- Air no formatea R Markdown ni Sweave: esos se guardan sin formatear.
      r = { "air", lsp_format = "never" },
      rmd = { lsp_format = "never" },
      rnw = { lsp_format = "never" },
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
      -- Son datos: no se formatean (prettierd tampoco sabe leerlos)
      csv = { lsp_format = "never" },
      tsv = { lsp_format = "never" },

      -- Quarto no se formatea: prettierd lo excluye en su condición (abajo)

      -- Configuraciones y deployment
      -- SQL de PostgreSQL/PostGIS y DuckDB. Antes era prettierd, que no sabe leer SQL y se quedaba
      -- colgado (2026-12-21). Dialecto: lo deduce, o «-- dialecto: duckdb» en las primeras líneas.
      sql = { "sql_local", lsp_format = "never", timeout_ms = 10000 },
    },

    formatters = {
      -- sql-formatter (de Mason) con los ajustes de scripts/formatear_sql.mjs
      sql_local = {
        command = "node",
        args = function()
          return {
            vim.fs.joinpath(vim.fn.stdpath("config"), "scripts", "formatear_sql.mjs"),
            vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "packages", "sql-formatter", "node_modules", "sql-formatter"),
            "$FILENAME",
          }
        end,
        stdin = true,
        condition = function(_, ctx)
          -- Un volcado de más de 1 MB no es código para formatear
          return vim.fn.getfsize(ctx.filename) < 1024 * 1024
            and vim.fn.executable("node") == 1
            and vim.fn.isdirectory(vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "packages", "sql-formatter")) == 1
        end,
      },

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

      -- R con Air. Antes era styler, pero nunca corría: su comprobación usaba 2>/dev/null,
      -- que cmd.exe no entiende, y arrancar R para formatear tardaba 3,6 s por guardado.
      -- Air no está en el PATH: se toma el que trae Positron (la versión más nueva).
      air = {
        command = function()
          if vim.g.air_ruta == nil then
            local ruta = vim.fn.exepath("air")
            if ruta == "" then
              local mejor, version
              local patron = vim.fs.joinpath(vim.env.USERPROFILE or "", ".positron", "extensions",
                "posit.air-vscode-*", "bundled", "bin", "air.exe")
              -- true: sin esto, 'wildignore' (que excluye *.exe) dejaba la lista vacía
              for _, exe in ipairs(vim.fn.glob(patron, true, true)) do
                local v = vim.version.parse(exe:match("air%-vscode%-([%d%.]+)") or "")
                if v and (not version or vim.version.gt(v, version)) then
                  mejor, version = exe, v
                end
              end
              ruta = mejor or ""
            end
            vim.g.air_ruta = ruta
          end
          return vim.g.air_ruta ~= "" and vim.g.air_ruta or "air"
        end,
        -- Por la entrada estándar: sin esto, conform escribe un archivo temporal en la
        -- carpeta del proyecto en cada guardado (en OneDrive, se sincronizaría)
        args = { "format", "--stdin-file-path", "$FILENAME" },
        stdin = true,
        condition = function(self, ctx)
          return vim.fn.executable(self:command(ctx)) == 1
        end,
      },
    },
  },
}
