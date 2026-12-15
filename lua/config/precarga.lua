-- Precarga en la pantalla de inicio (2026-12-14)
--
-- LazyVim deja sin cargar los complementos «de archivo» (LSP, formateo, git, pliegues…)
-- hasta que se abre el primero. Desde la pantalla de inicio eso se pagaba entero al
-- pulsar el número de un archivo reciente: Neovim se congelaba 1,2 s (medido abriendo
-- rgee.R: nvim-lspconfig 305 ms, conform 104, mason 99, gitsigns 98, nvim-ufo 45…).
--
-- Aquí se cargan mientras la pantalla de inicio está a la vista, de a uno y con pausas,
-- para que el menú siga respondiendo. Si abres un archivo antes de que termine, se
-- detiene y lazy.nvim carga lo que falte, como siempre. Si Neovim se abre con un
-- archivo, no hace nada.
local M = {}

-- Eventos con los que LazyVim carga complementos al abrir un archivo
local EVENTOS = {
  LazyFile = true, ["User LazyFile"] = true,
  BufReadPre = true, BufReadPost = true, BufRead = true, BufNewFile = true,
}

-- No se adelantan:
-- * persistence: al cargarse empieza a guardar la sesión al salir; si sales desde la
--   pantalla de inicio podría reemplazar la sesión guardada.
local EXCLUIR = { ["persistence.nvim"] = true }

local PAUSA_MS = 15 -- entre complemento y complemento: deja pasar las teclas

M.estado = { cargados = {}, tiempo_ms = 0, detenido = nil }

--- Complementos que aún no se cargaron y que se cargarían al abrir un archivo
function M.pendientes()
  local Plugin = require("lazy.core.plugin")
  local lista = {}
  for nombre, p in pairs(require("lazy.core.config").plugins) do
    if not p._.loaded and p._.cond ~= false and not EXCLUIR[nombre] then
      for _, ev in ipairs(Plugin.values(p, "event", true)) do
        local id = type(ev) == "table" and ev.id or ev
        if EVENTOS[id] then
          table.insert(lista, nombre)
          break
        end
      end
    end
  end
  table.sort(lista) -- orden estable: el resultado no depende de la tabla
  return lista
end

local function en_inicio()
  return vim.bo.filetype == "snacks_dashboard"
end

-- Lenguajes de Treesitter de los archivos recientes (los que muestra la pantalla de
-- inicio): compilar sus consultas de resaltado tarda 50-100 ms la primera vez que se
-- abre un archivo de ese lenguaje. Un .qmd también usa R, Python y markdown_inline.
local EXTRA = { markdown = { "markdown_inline", "r", "python", "yaml" } }

function M.lenguajes_recientes(max)
  local langs, vistos, n = {}, {}, 0
  local function agregar(lang)
    if lang and not vistos[lang] then
      vistos[lang] = true
      table.insert(langs, lang)
    end
  end
  for _, f in ipairs(vim.v.oldfiles) do
    if n >= (max or 5) then
      break
    end
    if vim.uv.fs_stat(f) then
      n = n + 1
      local ft = vim.filetype.match({ filename = f })
      local lang = ft and vim.treesitter.language.get_lang(ft)
      agregar(lang)
      for _, extra in ipairs(EXTRA[lang] or {}) do
        agregar(extra)
      end
    end
  end
  return langs
end

local function calentar_treesitter(lang)
  if not pcall(vim.treesitter.language.add, lang) then
    return false
  end
  for _, q in ipairs({ "highlights", "injections" }) do
    pcall(vim.treesitter.query.get, lang, q)
  end
  return true
end

function M.iniciar()
  local cola = M.pendientes()
  for _, lang in ipairs(M.lenguajes_recientes(5)) do
    table.insert(cola, "ts:" .. lang)
  end
  if #cola == 0 then
    return
  end
  local abierto = false
  local grupo = vim.api.nvim_create_augroup("precarga_inicio", { clear = true })
  -- Al leer un archivo se detiene: lazy.nvim carga lo que falte con su evento
  vim.api.nvim_create_autocmd("BufReadPre", {
    group = grupo,
    once = true,
    callback = function() abierto = true end,
  })

  local function paso()
    if abierto or not en_inicio() then
      M.estado.detenido = abierto and "se abrió un archivo" or "se dejó la pantalla de inicio"
      pcall(vim.api.nvim_del_augroup_by_id, grupo)
      return
    end
    local nombre = table.remove(cola, 1)
    if not nombre then
      pcall(vim.api.nvim_del_augroup_by_id, grupo)
      return
    end
    local p = require("lazy.core.config").plugins[nombre]
    if nombre:sub(1, 3) == "ts:" then
      local t = vim.uv.hrtime()
      local ok = calentar_treesitter(nombre:sub(4))
      local ms = (vim.uv.hrtime() - t) / 1e6
      M.estado.tiempo_ms = M.estado.tiempo_ms + ms
      table.insert(M.estado.cargados, string.format("%s %.0f ms%s", nombre, ms, ok and "" or " (sin analizador)"))
    elseif p and not p._.loaded then
      local t = vim.uv.hrtime()
      local ok = pcall(require("lazy").load, { plugins = { nombre } })
      local ms = (vim.uv.hrtime() - t) / 1e6
      M.estado.tiempo_ms = M.estado.tiempo_ms + ms
      table.insert(M.estado.cargados, string.format("%s %.0f ms%s", nombre, ms, ok and "" or " (falló)"))
    end
    vim.defer_fn(paso, PAUSA_MS)
  end
  paso()
end

function M.setup()
  vim.api.nvim_create_autocmd("User", {
    pattern = "VeryLazy",
    once = true,
    callback = function()
      -- Después de VeryLazy (barra de estado, which-key…), para no competir con ellos
      vim.defer_fn(function()
        if en_inicio() then
          M.iniciar()
        end
      end, 50)
    end,
  })
end

return M
