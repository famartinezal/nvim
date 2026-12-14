-- Reconoce el código de un archivo: bloques de Quarto, celdas "# %%", párrafos e
-- instrucciones completas. No envía nada: de eso se encarga consola.lua.
-- Todas las filas empiezan en 1 e incluyen la última.
local M = {}

local con_bloques = { quarto = true, rmd = true, markdown = true }

-- Nombre del lenguaje según el tipo de archivo
local por_tipo = { r = "r", python = "python", julia = "julia", sql = "sql" }

local function lineas_de(buf, ini, fin)
  return vim.api.nvim_buf_get_lines(buf or 0, ini - 1, fin, false)
end

local function vacia(l)
  return not l:find("%S")
end

function M.tiene_bloques(buf)
  return con_bloques[vim.bo[buf or 0].filetype] == true
end

-- Bloques ejecutables: ```{r}, ```{python}... Los de ejemplo (```r) se saltan.
function M.bloques(buf)
  local bloques, abierto = {}, nil
  for i, l in ipairs(vim.api.nvim_buf_get_lines(buf or 0, 0, -1, false)) do
    local cerca, resto = l:match("^%s*(```+)(.*)$")
    if not cerca then
      cerca, resto = l:match("^%s*(~~~+)(.*)$")
    end
    if abierto then
      if cerca and cerca:sub(1, 1) == abierto.cerca:sub(1, 1) and #cerca >= #abierto.cerca and vacia(resto) then
        if abierto.lang then
          abierto.fin, abierto.cierre = i - 1, i
          bloques[#bloques + 1] = abierto
        end
        abierto = nil
      elseif abierto.lang and l:match("^%s*[#/%-]+|%s*eval:%s*false") then
        abierto.sin_ejecutar = true
      end
    elseif cerca then
      local lang, opciones = resto:match("^%s*{%s*([%a][%w_]*)(.*)}%s*$")
      abierto = { cerca = cerca, lang = lang and lang:lower(), apertura = i, ini = i + 1 }
      if opciones and opciones:match("eval%s*=%s*F") then
        abierto.sin_ejecutar = true
      end
    end
  end
  return bloques
end

-- Zona de código donde está la fila: el bloque de Quarto, o todo el archivo en un script
function M.zona(buf, fila)
  buf = buf or 0
  if not M.tiene_bloques(buf) then
    local lang = por_tipo[vim.bo[buf].filetype]
    return lang and { lang = lang, ini = 1, fin = vim.api.nvim_buf_line_count(buf) } or nil
  end
  for _, b in ipairs(M.bloques(buf)) do
    if fila >= b.apertura and fila <= b.cierre then
      return b
    end
  end
end

local function marca(l)
  return l:match("^%s*#%s*%%%%") ~= nil
end
M.es_marca = marca

-- ¿El script está dividido en celdas "# %%"?
function M.tiene_celdas(buf)
  for _, l in ipairs(vim.api.nvim_buf_get_lines(buf or 0, 0, -1, false)) do
    if marca(l) then
      return true
    end
  end
  return false
end

-- Primera fila con texto desde `desde`, o nil si ya no queda ninguna
function M.siguiente_con_texto(buf, desde)
  local total = vim.api.nvim_buf_line_count(buf or 0)
  for i = desde, total do
    if not vacia(lineas_de(buf, i, i)[1]) then
      return i
    end
  end
end

-- Celda: el bloque de Quarto, o lo que hay entre dos marcas "# %%" en un script.
-- La marca pertenece a la celda que abre.
function M.celda(buf, fila)
  local z = M.zona(buf, fila)
  if not z or M.tiene_bloques(buf) then
    return z
  end
  local ls = lineas_de(buf, 1, z.fin)
  local ini, fin = 1, z.fin
  for i = fila, 1, -1 do
    if marca(ls[i]) then
      ini = i + 1
      break
    end
  end
  for i = fila + 1, z.fin do
    if marca(ls[i]) then
      fin = i - 1
      break
    end
  end
  return { lang = z.lang, ini = ini, fin = fin }
end

-- Líneas seguidas sin espacios en blanco, sin salir de la celda
function M.parrafo(buf, fila)
  local c = M.celda(buf, fila)
  if not c or c.ini > c.fin then
    return nil
  end
  local ls = lineas_de(buf, 1, c.fin)
  local ini = math.min(math.max(fila, c.ini), c.fin)
  while ini < c.fin and vacia(ls[ini]) do
    ini = ini + 1
  end
  local fin = ini
  while ini > c.ini and not vacia(ls[ini - 1]) do
    ini = ini - 1
  end
  while fin < c.fin and not vacia(ls[fin + 1]) do
    fin = fin + 1
  end
  return { lang = c.lang, ini = ini, fin = fin }
end

-- Instrucción completa donde está el cursor (una función, un ciclo, una cadena con |> o
-- +), y la fila donde empieza la siguiente. Si el cursor está en un comentario o en
-- una línea vacía, toma la que sigue.
function M.instruccion(buf, fila)
  local z = M.zona(buf, fila)
  if not z or z.ini > z.fin then
    return nil
  end
  local texto = table.concat(lineas_de(buf, z.ini, z.fin), "\n")
  local ok, lector = pcall(vim.treesitter.get_string_parser, texto, z.lang)
  local nodos = {}
  if ok then
    local raiz = lector:parse()[1]:root()
    for nodo in raiz:iter_children() do
      if nodo:named() and nodo:type() ~= "comment" then
        local a, _, b, col = nodo:range()
        if col == 0 and b > a then
          b = b - 1 -- el nodo termina justo al empezar la línea siguiente
        end
        local anterior = nodos[#nodos]
        local n = { ini = z.ini + a, fin = z.ini + b, error = nodo:has_error() }
        if anterior and n.ini <= anterior.fin then -- dos instrucciones en la misma línea
          anterior.fin = math.max(anterior.fin, n.fin)
          anterior.error = anterior.error or n.error
        else
          nodos[#nodos + 1] = n
        end
      end
    end
  end
  for i, n in ipairs(nodos) do
    if fila <= n.fin then
      if n.error then
        break
      end
      local siguiente = nodos[i + 1]
      return { lang = z.lang, ini = n.ini, fin = n.fin, siguiente = siguiente and siguiente.ini }
    end
  end
  if ok and #nodos > 0 and fila > nodos[#nodos].fin then
    return nil -- no queda nada por ejecutar en esta zona
  end
  -- Código a medio escribir, o lenguaje sin analizador: se usa el párrafo
  return M.parrafo(buf, fila)
end

return M
