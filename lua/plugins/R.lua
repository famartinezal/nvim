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
  -- Ajustes sobre el extra lang.r de LazyVim (que ya pone R_args, el analizador y neotest)
  {
    "R-nvim/R.nvim",
    lazy = true,
    -- Se carga con archivos de R reales. Las copias ocultas que otter crea dentro de un
    -- .qmd (nombre.qmd.otter.R) no lo activan: así abrir un Quarto no compila con make,
    -- no consulta reg.exe ni arranca un segundo servidor de R (medido el 2026-12-09).
    init = function()
      local grupo = vim.api.nvim_create_augroup("cargar_rnvim", { clear = true })
      vim.api.nvim_create_autocmd("FileType", {
        group = grupo,
        pattern = { "r", "rmd", "rnoweb", "rhelp", "rdoc" },
        callback = function(ev)
          if vim.api.nvim_buf_get_name(ev.buf):find(".otter.", 1, true) then
            return
          end
          vim.api.nvim_del_augroup_by_id(grupo)
          require("lazy").load({ plugins = { "R.nvim" } })
          -- Como hace lazy con ft: repetir FileType para que se apliquen los ftplugin de R.nvim
          vim.api.nvim_exec_autocmds("FileType", { buffer = ev.buf, modeline = false })
        end,
      })
    end,
    opts = {
      -- Este hook reemplaza el del extra: sin los atajos <Enter> y con K sin :Man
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
      -- make de Rtools, por si se abrió un archivo de R antes de VeryLazy
      require("config.rutas").agregar_rtools()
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

  -- Los analizadores r y rnoweb los instala el extra lang.r de LazyVim. Aquí no se
  -- define config para nvim-treesitter: reemplazaría el de LazyVim, que es el que
  -- activa resaltado, sangría y plegado en cada tipo de archivo.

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
          -- En .qmd/.Rmd, languageserver deja en blanco todo lo que no es R antes de
          -- pasar lintr; así cada línea después de la última celda de R salía marcada
          -- con «Remove trailing blank lines.» (también la celda de JavaScript). Ese
          -- aviso no tiene sentido en documentos; los demás de lintr se conservan.
          handlers = {
            ["textDocument/publishDiagnostics"] = function(err, result, ctx)
              if result and result.diagnostics and (result.uri or ""):lower():match("%.[qr]md$") then
                result.diagnostics = vim.tbl_filter(function(d)
                  return d.message ~= "Remove trailing blank lines."
                end, result.diagnostics)
              end
              return vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx)
            end,
          },
        },
      },
    },
  },
}
