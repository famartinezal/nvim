-- Rutas y programas que cambian entre Windows y Linux.
-- En Windows se usa la variable OneDriveCommercial; en Linux, ~/Dropbox.
local M = {}

M.es_windows = vim.fn.has("win32") == 1

local documentos = vim.env.OneDriveCommercial and (vim.env.OneDriveCommercial .. "/Documents") or "~/Documents"

local function ruta(windows, linux)
  return vim.fs.normalize(M.es_windows and (documentos .. windows) or linux)
end

M.boveda = ruta("/Notes", "~/Dropbox/Notes")
M.bibliografia = ruta("/clasificación/cy_colombia/code/biblio.bib", "~/Dropbox/cy_colombia/code/biblio.bib")

-- Con barras normales: en Windows, "\7" dentro de un patrón produce el error E65
M.config = vim.fs.normalize(vim.fn.stdpath("config"))

-- R.nvim necesita make, que viene con Rtools. Se agrega al final del PATH y solo
-- dentro de Neovim, para no tapar otros programas.
-- Cada vim.fn.executable() recorre todo el PATH (unos 60 ms en este equipo), así que no
-- se llama al arrancar: corre en VeryLazy (init.lua) o al cargar R.nvim, y solo una vez.
function M.agregar_rtools()
  if not M.es_windows or M._rtools_listo then
    return
  end
  M._rtools_listo = true
  -- make busca un compilador llamado cc; en Windows se llama gcc (en Windows no hay cc)
  if not vim.env.CC then
    vim.env.CC = "gcc"
  end
  -- Se mira la carpeta de Rtools directamente, sin buscar make en el PATH. Va al final,
  -- así que un make que ya esté en el PATH sigue teniendo prioridad.
  local carpetas = vim.fn.glob("C:/rtools*/usr/bin", true, true)
  local ultima = carpetas[#carpetas]
  if not ultima then
    return
  end
  local carpeta = (ultima:gsub("/", string.char(92)))
  if not vim.env.PATH:lower():find(carpeta:lower(), 1, true) then
    vim.env.PATH = vim.env.PATH .. ";" .. carpeta
  end
end

-- En Windows, python3 es solo un acceso a la tienda de Microsoft.
-- Se busca una sola vez por sesión: cada búsqueda en el PATH tarda unos 15 ms.
function M.python()
  if M._python then
    return M._python
  end
  for _, nombre in ipairs(M.es_windows and { "python" } or { "python3", "python" }) do
    local exe = vim.fn.exepath(nombre)
    if exe ~= "" then
      M._python = exe
      return exe
    end
  end
  return M.es_windows and "python" or "/usr/bin/python3"
end

-- psql no siempre está en el PATH de Windows: se busca donde lo instala PostgreSQL
function M.psql()
  if vim.fn.executable("psql") == 1 then
    return "psql"
  end
  local instalados = vim.fn.glob("C:/Program Files/PostgreSQL/*/bin/psql.exe", true, true)
  return instalados[#instalados]
end

local function existe(ruta_)
  return vim.uv.fs_stat(ruta_) ~= nil
end

local function carpeta_de(buf)
  local archivo = vim.api.nvim_buf_get_name(buf or 0)
  return vim.fs.normalize(archivo ~= "" and vim.fs.dirname(archivo) or vim.fn.getcwd())
end

-- ¿Ese Python tiene instalado un módulo?
function M.tiene_modulo(python, modulo)
  local base = vim.fs.dirname(python)
  return existe(base .. "/../Lib/site-packages/" .. modulo)
    or existe(base .. "/Lib/site-packages/" .. modulo)
    or #vim.fn.glob(base .. "/../lib/python*/site-packages/" .. modulo, true, true) > 0
end

-- Carpeta donde arranca la consola y carpeta donde trabaja. Un documento de Quarto
-- trabaja en su propia carpeta, como al compilarlo; un script, en la raíz del proyecto.
function M.carpetas_de(buf)
  local carpeta = carpeta_de(buf)
  local raiz = vim.fs.root(buf or 0, { "rproject.toml", "renv.lock", "_quarto.yml", "pyproject.toml", "pixi.toml" })
  if not raiz and not M.en_boveda(carpeta .. "/x") then
    raiz = vim.fs.root(buf or 0, ".git")
  end
  raiz = raiz and vim.fs.normalize(raiz) or carpeta
  local tipo = vim.bo[buf or 0].filetype
  if tipo ~= "quarto" and tipo ~= "rmd" then
    return raiz, raiz
  end
  return existe(raiz .. "/.Rprofile") and raiz or carpeta, carpeta
end

-- ¿El archivo está dentro de la bóveda de Obsidian?
function M.en_boveda(archivo)
  if not archivo or archivo == "" then
    return false
  end
  local a, b = vim.fs.normalize(archivo), M.boveda .. "/"
  if M.es_windows then
    a, b = a:lower(), b:lower()
  end
  return a:sub(1, #b) == b
end

-- Carpetas de la bóveda que no deben salir del equipo
function M.es_privado(archivo)
  if not M.en_boveda(archivo) then
    return false
  end
  local a = vim.fs.normalize(archivo):lower()
  for _, carpeta in ipairs({ "/70_personal/", "/99_archivo/", "/50_proyectos/" }) do
    if a:find(carpeta, 1, true) then
      return true
    end
  end
  return false
end

return M
