-- lua/plugins/r.lua

-- Carpeta bin\x64 de la versión de R más reciente en Program Files.
-- Sin R_path, R.nvim consulta el registro de Windows con reg.exe hasta cuatro veces
-- (unos 2 s) al abrir el primer archivo de R. Se recalcula en cada sesión, así que
-- sigue funcionando al instalar una versión nueva de R.
local function ruta_de_r()
  if vim.fn.has("win32") == 0 then
    return nil
  end
  local mejor, mejor_version
  for _, dir in ipairs(vim.fn.glob("C:/Program Files/R/R-*/bin/x64", false, true)) do
    local version = vim.version.parse(dir:match("R%-([%d%.]+)[/\\]bin") or "")
    if version and (not mejor_version or vim.version.gt(version, mejor_version)) then
      mejor, mejor_version = dir, version
    end
  end
  return mejor
end

return {
  -- Configuración principal para el desarrollo en R
  {
    "R-nvim/R.nvim",
    lazy = true,
    ft = { "r", "rmd", "rnoweb", "rhelp", "rdoc" }, -- Solo cargar para archivos de R
    opts = {
      -- Argumentos para iniciar la consola de R
      R_args = { "--quiet", "--no-save" },
      hook = {
        on_filetype = function()
          -- Clear keywordprg to prevent :Man command errors with K key
          vim.bo.keywordprg = ""
          
          -- Integración con which-key para una mejor visibilidad de los atajos
          local wk = require("which-key")
          wk.add({
            buffer = true,
            mode = { "n", "v" },
            { "<localleader>a", group = "all" },
            { "<localleader>b", group = "between marks" },
            { "<localleader>c", group = "chunks" },
            { "<localleader>f", group = "functions" },
            { "<localleader>g", group = "goto" },
            { "<localleader>i", group = "install" },
            { "<localleader>k", group = "knit" },
            { "<localleader>p", group = "paragraph" },
            { "<localleader>q", group = "quarto" },
            { "<localleader>r", group = "r general" },
            { "<localleader>s", group = "split or send" },
            { "<localleader>t", group = "terminal" },
            { "<localleader>v", group = "view" },
          })
        end,
      },
    },
    config = function(_, opts)
      -- Asegura que la ventana de salida de R siga el esquema de colores
      vim.g.rout_follow_colorscheme = true
      -- En Windows, R.nvim avisa que falta el analizador de R aunque esté instalado,
      -- porque busca su ruta con "/" y llega con la otra barra
      local registro = require("r.log")
      local avisar = registro.warn
      registro.warn = function(msg, ...)
        if msg:find("requires the tree-sitter parser", 1, true) and vim.treesitter.language.add("r") then
          return
        end
        return avisar(msg, ...)
      end
      opts.R_path = opts.R_path or ruta_de_r()
      require("r").setup(opts)
      -- Usa la UI de Neovim para abrir archivos (como PDFs) si no se especifica un visor
      require("r.pdf.generic").open = vim.ui.open
    end,
  },

  -- Configuración mejorada de Treesitter para R
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      -- Asegurar que los parsers de R están instalados
      opts.ensure_installed = opts.ensure_installed or {}
      vim.list_extend(opts.ensure_installed, { "r", "rnoweb" })
      
      -- Configuración específica para highlighting
      opts.highlight = opts.highlight or {}
      opts.highlight.enable = true
      -- Habilitar vim regex highlighting para R como backup
      opts.highlight.additional_vim_regex_highlighting = { "r" }
      
      -- Configurar que no se deshabilite para ningún lenguaje
      opts.highlight.disable = function(lang, buf)
        return false
      end
      
      -- Habilitar indentación con treesitter para R
      opts.indent = opts.indent or {}
      opts.indent.enable = true
      
      -- Habilitar folding para R
      opts.fold = opts.fold or {}
      opts.fold.enable = true
      
      return opts
    end,
    config = function(_, opts)
      local ok, ts = pcall(require, "nvim-treesitter")
      if not ok then
        local legacy_ok, legacy_ts = pcall(require, "nvim-treesitter.configs")
        if not legacy_ok then
          vim.notify(
            "nvim-treesitter no está disponible: omitiendo configuración específica de R",
            vim.log.levels.WARN
          )
          return
        end
        ts = legacy_ts
      end

      if ts.setup then
        ts.setup(opts)
      end

      -- Forzar instalación de parser R si no está presente
      vim.defer_fn(function()
        local has_r = false

        local parsers_ok, parsers = pcall(require, "nvim-treesitter.parsers")
        if parsers_ok and type(parsers.has_parser) == "function" then
          has_r = parsers.has_parser("r")
        end

        if not has_r and ts and type(ts.get_installed) == "function" then
          has_r = vim.tbl_contains(ts.get_installed("parsers") or {}, "r")
        end

        if not has_r then
          vim.cmd("TSInstall r")
        end
      end, 1000)
    end,
  },

  -- Configuración del servidor de lenguaje (LSP) para R
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        r_language_server = {
          -- Usar el paquete languageserver de mi R; la copia de Mason queda incompleta
          mason = false,
          cmd = { "R", "--no-echo", "-e", "languageserver::run()" },
          offset_encoding = "utf-8",
          -- Lógica para detectar la raíz de un proyecto de R
          root_markers = { "DESCRIPTION", "NAMESPACE", ".Rbuildignore", ".git" },
        },
      },
    },
  },

  -- Integración con Neotest para ejecutar tests de testthat
  {
    "nvim-neotest/neotest",
    optional = true,
    dependencies = {
      "shunsambongi/neotest-testthat",
    },
    opts = {
      adapters = {
        ["neotest-testthat"] = {},
      },
    },
  },
}
