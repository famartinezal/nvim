return {
  {
    "mason-org/mason.nvim",
    opts = {
      -- Solo instalar herramientas para los lenguajes que realmente usas
      ensure_installed = {
        -- Python
        "pyright", -- LSP Python
        "ruff", -- Ruff CLI (lint/format)
        "debugpy", -- Debugger Python
        -- Nota: Se eliminan otros formatters de Python (black/autopep8/yapf)
        "markdownlint", -- Markdown linter
        "markdownlint-cli2",
        "markdown-toc",

        -- R
        "r-languageserver", -- LSP R

        -- Rust
        "rust-analyzer", -- LSP Rust
        "codelldb", -- Debugger Rust

        -- LaTeX
        "texlab", -- LSP LaTeX
        "latexindent", -- Formatter LaTeX

        -- Julia
        "julia-lsp", -- LSP Julia

        -- JavaScript/TypeScript
        "typescript-language-server", -- TypeScript LSP
        "eslint_d", -- Fast ESLint daemon
        "deno", -- Runtime for typst-preview
        "json-lsp", -- JSON LSP
        
        -- Formatters/Linters generales
        "prettierd", -- Prettier daemon (más rápido que prettier)
        "stylua", -- Lua formatter (para config nvim)
        "shfmt", -- Shell script formatter
        "shellcheck", -- Linter para scripts bash
        -- "bibtex-tidy", -- BibTeX formatter (commented - enable if needed)
        -- "sqlfluff", -- SQL formatter and linter (commented - enable if needed)

        -- Geospatial/Data workflows
        "taplo", -- TOML LSP (pyproject.toml, config files)
        "yaml-language-server", -- YAML LSP (docker-compose, CI/CD)
        "dockerfile-language-server", -- Docker LSP
        "sqls", -- SQL LSP
        "sqlls", -- SQL Language Server

        -- XML/HTML
        "lemminx", -- XML LSP (Eclipse LemMinX)
        "html-lsp", -- HTML LSP (often used with XML)
        -- Note: XML formatting handled by xmllint (system tool) or LSP

        -- Markdown
        "marksman", -- Markdown LSP

        -- Utilidades
        "lua-language-server", -- LSP Lua (para configuración nvim)
        -- Typst
        "tinymist", -- Typst LSP
      },
    },
  },
  {
    "mason-org/mason-lspconfig.nvim",
    opts = {
      -- Auto-instalar LSPs configurados
      ensure_installed = {
        "pyright", -- Python (inteligencia)
        "ruff",    -- Ruff LSP (diagnósticos rápidos)
        "r_language_server", -- R (this is correct for mason-lspconfig)
        "rust_analyzer", -- Rust
        "texlab", -- LaTeX
        "julials", -- Julia (this is correct for mason-lspconfig)
        "lua_ls", -- Lua
        "sqls", -- SQL
        "taplo", -- TOML
        "yamlls", -- YAML
        "dockerls", -- Docker
        "lemminx", -- XML (Eclipse LemMinX)
        "html", -- HTML
        "marksman", -- Markdown
        "tsserver", -- TypeScript (alternative name)
        "tinymist", -- Typst LSP
      },
    },
  },
}
