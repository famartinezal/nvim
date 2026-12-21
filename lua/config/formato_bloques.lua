-- Dar formato a los bloques de código de Quarto y R Markdown (<leader>cF), sin tocar el texto.
-- El «injected» de conform lanza un programa por bloque: con 200 bloques no terminaba. Aquí se
-- juntan los bloques de R (Air) o de Python (Ruff), separados por una marca, y se formatean de
-- una vez. Si uno tiene un error de sintaxis, se aparta ese y se formatean los demás.
-- Las opciones «#|» no se envían: Ruff las cambiaría a «# |» y Quarto dejaría de leerlas.

local M = {}
local MARCA = "# @bloque-nvim@"

local function correr(lang, lineas, buf)
  local conform = require("conform")
  local nombre = ({ r = "air", python = "ruff_format", sql = "sql_local" })[lang]
  local info = conform.get_formatter_info(nombre, buf)
  if not info.available then
    return nil
  end
  local base = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":p:r")
  local args = lang == "r" and { "format", "--stdin-file-path", base .. ".R" }
    or lang == "python" and { "format", "--stdin-filename", base .. ".py", "-" }
    or vim.list_extend(vim.list_slice(conform.formatters.sql_local.args(), 1, 2), { base .. ".sql" })
  local ok, r = pcall(function()
    return vim.system(vim.list_extend({ info.command }, args), { stdin = table.concat(lineas, "\n") .. "\n" }):wait(15000)
  end)
  if not ok or r.code ~= 0 or not r.stdout then
    return nil
  end
  return vim.split((r.stdout:gsub("\r\n", "\n"):gsub("\n+$", "")), "\n", { plain = true })
end

local function recortar(l)
  while l[1] and not l[1]:find("%S") do table.remove(l, 1) end
  while l[#l] and not l[#l]:find("%S") do table.remove(l) end
  return l
end

-- Formatea la lista de bloques; ante un error la parte en dos hasta aislar el bloque malo
local function formatear(lang, lista, buf, malos)
  if #lista == 0 then
    return
  end
  local todo = {}
  for _, b in ipairs(lista) do
    todo[#todo + 1] = MARCA
    vim.list_extend(todo, b.codigo)
  end
  local sale = correr(lang, #lista == 1 and lista[1].codigo or todo, buf)
  if sale and #lista == 1 then
    lista[1].nuevo = recortar(sale)
    return
  elseif sale then
    local partes = {}
    for _, l in ipairs(sale) do
      if vim.trim(l) == MARCA then
        partes[#partes + 1] = {}
      elseif partes[#partes] then
        table.insert(partes[#partes], l)
      end
    end
    if #partes == #lista then
      for i, b in ipairs(lista) do b.nuevo = recortar(partes[i]) end
      return
    end
  end
  if #lista == 1 then
    malos[#malos + 1] = lista[1].s
    return
  end
  local m = math.floor(#lista / 2)
  formatear(lang, vim.list_slice(lista, 1, m), buf, malos)
  formatear(lang, vim.list_slice(lista, m + 1), buf, malos)
end

function M.formatear()
  local buf = vim.api.nvim_get_current_buf()
  local lineas = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local por_lang, cierre, b = { r = {}, python = {}, sql = {} }, nil, nil
  for i, l in ipairs(lineas) do
    if cierre then
      if l:match("^`+%s*$") and #l:match("^`+") >= cierre then
        if b and #b.codigo > 0 and table.concat(b.codigo):find("%S") then
          b.e = i - 1
          table.insert(por_lang[b.lang], b)
        end
        cierre, b = nil, nil
      elseif b and #b.codigo == 0 and (l:match("^#|") or l:match("^%-%-|")) then
        b.s = i + 1
      elseif b then
        table.insert(b.codigo, l)
      end
    else
      local marcas, lang = l:match("^(```+)%s*{(%w+)")
      if marcas then
        lang = lang:lower()
        cierre = #marcas
        b = por_lang[lang] and { lang = lang, s = i + 1, codigo = {} } or nil
      elseif l:match("^```+") then
        cierre = #l:match("^`+")
      end
    end
  end
  local malos, todos = {}, {}
  formatear("r", por_lang.r, buf, malos)
  formatear("python", por_lang.python, buf, malos)
  -- SQL va de uno en uno: un bloque sin «;» final se uniría con el siguiente
  for _, x in ipairs(por_lang.sql) do formatear("sql", { x }, buf, malos) end
  for _, lista in pairs(por_lang) do vim.list_extend(todos, lista) end
  table.sort(todos, function(x, y) return x.s > y.s end)
  local n = 0
  for _, x in ipairs(todos) do
    if x.nuevo and not vim.deep_equal(x.nuevo, vim.list_slice(lineas, x.s, x.e)) then
      if n > 0 then pcall(vim.cmd.undojoin) end
      vim.api.nvim_buf_set_lines(buf, x.s - 1, x.e, false, x.nuevo)
      n = n + 1
    end
  end
  table.sort(malos)
  vim.notify(("Formato: %d de %d bloques cambiaron."):format(n, #todos)
    .. (#malos > 0 and ("\nNo se pudieron leer los de las líneas " .. table.concat(malos, ", ") .. ": quedaron igual.") or ""),
    #malos > 0 and vim.log.levels.WARN or vim.log.levels.INFO, { title = "Formato" })
end

return M
