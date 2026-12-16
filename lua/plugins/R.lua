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

-- R.nvim ejecuta "make" para compilar rnvimserver cada vez que arranca, y Neovim espera
-- a que termine. Aunque no haya nada que compilar, el make de Rtools (MSYS2) tardaba
-- 11–12 s en arrancar en este equipo (medido el 2026-12-12; la segunda vez seguida,
-- 0,2 s), y Neovim quedaba congelado al abrir cada archivo de R. Aquí, si el ejecutable
-- ya es más nuevo que todo su código fuente, se responde lo mismo que make sin llamarlo.
-- Si cambió algo (al actualizar R.nvim), make se ejecuta como siempre.
local function rnvimserver_al_dia(carpeta)
  local exe = vim.uv.fs_stat(carpeta .. "/rnvimserver.exe")
  if not exe then
    return false
  end
  local fuentes = vim.fn.glob(carpeta .. "/*.[ch]", true, true)
  vim.list_extend(fuentes, { carpeta .. "/Makefile", carpeta .. "/../nvimcom/src/common.c" })
  for _, f in ipairs(fuentes) do
    local s = vim.uv.fs_stat(f)
    if not s or s.mtime.sec > exe.mtime.sec
      or (s.mtime.sec == exe.mtime.sec and s.mtime.nsec > exe.mtime.nsec) then
      return false
    end
  end
  return true
end

local function omitir_make_innecesario()
  if vim.fn.has("win32") == 0 or vim.g.r_make_omitido then
    return
  end
  vim.g.r_make_omitido = true
  local system = vim.system
  vim.system = function(cmd, opts, on_exit)
    local cwd = opts and opts.cwd and vim.fs.normalize(opts.cwd) or ""
    if type(cmd) == "table" and cmd[1] == "make" and #cmd == 1 and cwd:match("/rnvimserver$")
      and rnvimserver_al_dia(cwd) then
      local r = { code = 0, signal = 0, stdout = "make: Nothing to be done for 'all'.\n", stderr = "" }
      if on_exit then
        vim.schedule(function() on_exit(r) end)
      end
      return {
        pid = 0,
        wait = function() return r end,
        kill = function() end,
        write = function() end,
        is_closing = function() return true end,
      }
    end
    return system(cmd, opts, on_exit)
  end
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
          -- Repetir FileType solo para cargar los ftplugin de R.nvim (r_rnvim.lua…), que es
          -- todo lo que trae. Antes se repetía para todos (treesitter, LSP, consola…) y
          -- costaba unos 70 ms más al abrir cada primer archivo de R (medido el 2026-12-14).
          -- R.nvim solo pone teclas con <localleader>: no tapa las de consola.lua.
          vim.api.nvim_exec_autocmds("FileType", { group = "filetypeplugin", buffer = ev.buf, modeline = false })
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
      omitir_make_innecesario()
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
          -- Raíz del proyecto: primero las marcas de un proyecto de R o Quarto, luego .git y,
          -- si no hay ninguna, la carpeta del archivo. lspconfig usaba .git o la carpeta de
          -- usuario entera (root_dir gana a root_markers): con un .qmd de AMTEC la raíz era
          -- ambientes (143 479 archivos) o C:\Users\70sissoporte (comprobado 2026-12-16).
          root_dir = function(bufnr, on_dir)
            -- Una sola función: vim.fs.root no admite funciones dentro de una lista de marcas
            local function de_proyecto(nombre)
              return nombre == "DESCRIPTION" or nombre == "renv.lock" or nombre == "_quarto.yml"
                or nombre:match("%.Rproj$") ~= nil
            end
            on_dir(vim.fs.root(bufnr, de_proyecto) or vim.fs.root(bufnr, ".git")
              or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
          end,
          -- Sin vigilar los cambios de archivos de toda la raíz: con la carpeta de usuario,
          -- Neovim gastaba 2,8 s de CPU cada 10 s en reposo; sin la vigilancia, 0,16 s.
          capabilities = { workspace = { didChangeWatchedFiles = { dynamicRegistration = false } } },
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
