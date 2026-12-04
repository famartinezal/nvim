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
function M.agregar_rtools()
  if not M.es_windows then
    return
  end
  -- make busca un compilador llamado cc; en Windows se llama gcc
  if not vim.env.CC and vim.fn.executable("cc") == 0 and vim.fn.executable("gcc") == 1 then
    vim.env.CC = "gcc"
  end
  if vim.fn.executable("make") == 1 then
    return
  end
  local carpetas = vim.fn.glob("C:/rtools*/usr/bin", true, true)
  local ultima = carpetas[#carpetas]
  if ultima then
    vim.env.PATH = vim.env.PATH .. ";" .. ultima:gsub("/", string.char(92))
  end
end

-- En Windows, python3 es solo un acceso a la tienda de Microsoft
function M.python()
  for _, nombre in ipairs(M.es_windows and { "python" } or { "python3", "python" }) do
    local exe = vim.fn.exepath(nombre)
    if exe ~= "" then
      return exe
    end
  end
  return M.es_windows and "python" or "/usr/bin/python3"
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
