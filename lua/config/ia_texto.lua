-- Llevar una respuesta de la IA a una nota Markdown o a un documento Quarto.
--
-- En un script solo interesa el código de la respuesta. En una nota el texto también es
-- contenido y las marcas ```r hacen falta. Lo usa config/ia_aplicar.lua (Ctrl+y, Ctrl+Enter, gp,
-- gP y <leader>ay) cuando el destino es uno de estos archivos (2026-12-21):
--   · Lleva la respuesta donde está el cursor, con texto y código; sobre un bloque, solo ese.
--   · Un bloque ```markdown entra sin su envoltura.
--   · Si es una versión corregida de algo que ya está en la nota, lo actualiza en su sitio.
--   · Dentro de un bloque de código de la nota entra solo el código, sin marcas.
--   · Si no, se inserta después del párrafo del cursor, con una línea vacía a cada lado.

local M = {}

local TIPOS = { markdown = true, quarto = true, rmd = true }
local EJECUTABLES = { r = true, python = true, julia = true }
local DOCUMENTO = { markdown = true, md = true, quarto = true, qmd = true, rmd = true }

function M.es_texto(buf)
  return TIPOS[vim.bo[buf].filetype] == true
end

--- ¿El bloque del chat trae texto Markdown y no código?
function M.es_documento(bloque)
  return DOCUMENTO[(bloque.lang or ""):lower()] == true
end

local function vacia(l)
  return not (l and l:find("%S"))
end

local function recortar(lineas)
  local s, e = 1, #lineas
  while s <= e and vacia(lineas[s]) do s = s + 1 end
  while e >= s and vacia(lineas[e]) do e = e - 1 end
  return vim.list_slice(lineas, s, e)
end

--- Bloques de código de un documento: { ini, fin }, con las líneas de sus marcas.
local function bloques_de(lineas)
  local res, abierto = {}, nil
  for i, l in ipairs(lineas) do
    local cerca, resto = l:match("^%s*(```+)(.*)$")
    if not cerca then
      cerca, resto = l:match("^%s*(~~~+)(.*)$")
    end
    if cerca and not abierto and not resto:find("`", 1, true) then
      abierto = { ini = i, cerca = cerca }
    elseif cerca and abierto and cerca:sub(1, 1) == abierto.cerca:sub(1, 1) and #cerca >= #abierto.cerca and vacia(resto) then
      res[#res + 1] = { ini = abierto.ini, fin = i }
      abierto = nil
    end
  end
  if abierto then
    res[#res + 1] = { ini = abierto.ini, fin = #lineas + 1 }
  end
  return res
end

--- Última línea del encabezado YAML (0 si no tiene).
local function fin_yaml(lineas)
  if lineas[1] and lineas[1]:match("^%-%-%-%s*$") then
    for i = 2, #lineas do
      if lineas[i]:match("^%-%-%-%s*$") or lineas[i]:match("^%.%.%.%s*$") then
        return i
      end
    end
  end
  return 0
end

----------------------------------------------------------------------------------------------
-- La respuesta, lista para una nota
----------------------------------------------------------------------------------------------

--- El bloque con sus marcas: tres comillas (más, si adentro ya las hay) y, en Quarto, ```{r}.
local function con_marcas(b, buf)
  local n = 3
  for _, l in ipairs(b.lineas) do
    local c = l:match("^%s*(```+)")
    if c then n = math.max(n, #c + 1) end
  end
  local lang = b.lang or ""
  if vim.bo[buf].filetype ~= "markdown" and EJECUTABLES[lang:lower()] then
    lang = "{" .. lang:lower() .. "}"
  end
  local res = { b.sangria .. ("`"):rep(n) .. lang }
  vim.list_extend(res, b.lineas)
  res[#res + 1] = b.sangria .. ("`"):rep(n)
  return res
end

--- Lo que se llevaría: { lineas, codigo?, ini, cortado, explicito }. `codigo` es el bloque, si lo
--- único que hay de código es uno. `explicito`: lo elegido es un bloque y no toda la respuesta.
---@param r { lineas: string[], ini: integer, fin: integer, bloques: table[], solo?: table }
function M.pieza(r, buf)
  local solo, docs = r.solo, vim.tbl_filter(M.es_documento, r.bloques)
  -- «Aquí está la nota corregida: ```markdown …```»: lo que sirve es el bloque
  if not solo and #docs == 1 then
    solo = docs[1]
  end
  if solo then
    local doc = M.es_documento(solo)
    return {
      lineas = doc and recortar(solo.lineas) or con_marcas(solo, buf), codigo = not doc and solo or nil,
      ini = solo.ini, cortado = solo.cortado, explicito = true,
    }
  end
  local res, i, cortado = {}, r.ini, false
  while i <= r.fin do
    local b = vim.iter(r.bloques):find(function(x) return x.ini == i end)
    if b then
      vim.list_extend(res, M.es_documento(b) and b.lineas or con_marcas(b, buf))
      cortado, i = cortado or b.cortado, b.fin + 1
    else
      res[#res + 1] = r.lineas[i]
      i = i + 1
    end
  end
  res = recortar(res)
  if #res == 0 then
    return nil
  end
  return { lineas = res, codigo = #r.bloques == 1 and r.bloques[1] or nil, ini = r.ini, cortado = cortado }
end

----------------------------------------------------------------------------------------------
-- ¿Es una versión de algo que ya está en la nota?
----------------------------------------------------------------------------------------------

--- Párrafos, listas, títulos y bloques de código, con sus palabras contadas.
local function trozos(lineas)
  local res, actual = {}, nil
  local codigo = {}
  for _, b in ipairs(bloques_de(lineas)) do codigo[b.ini] = math.min(b.fin, #lineas) end
  local yaml = fin_yaml(lineas)
  if yaml > 0 then codigo[1] = yaml end
  local function cerrar()
    if actual then
      local texto = table.concat(lineas, "\n", actual.s, actual.e)
      actual.texto, actual.bolsa, actual.n = vim.trim(texto), {}, 0
      -- %w no reconoce tildes ni ñ: los bytes de UTF-8 cuentan como letras
      for p in vim.fn.tolower(texto):gmatch("[%w\128-\255]+") do
        actual.bolsa[p] = (actual.bolsa[p] or 0) + 1
        actual.n = actual.n + 1
      end
      res[#res + 1] = actual
      actual = nil
    end
  end
  local i = 1
  while i <= #lineas do
    local l = lineas[i]
    if codigo[i] then
      cerrar()
      actual = { s = i, e = codigo[i] }
      i = codigo[i]
      cerrar()
    elseif vacia(l) then
      cerrar()
    elseif l:match("^#+%s") then
      cerrar()
      actual = { s = i, e = i, titulo = true }
      cerrar()
    elseif actual then
      actual.e = i
    else
      actual = { s = i, e = i }
    end
    i = i + 1
  end
  cerrar()
  return res
end

--- Parecido de 0 a 1 entre dos trozos: palabras en común. Los muy cortos deben ser iguales.
local function parecido(a, b)
  if a.texto == b.texto then
    return 1
  elseif a.n < 4 or b.n < 4 or (a.titulo ~= b.titulo) then
    return 0
  end
  local comunes = 0
  for p, n in pairs(a.bolsa) do comunes = comunes + math.min(n, b.bolsa[p] or 0) end
  local s = 2 * comunes / (a.n + b.n)
  return s >= 0.5 and s or 0
end

--- Si `nuevas` es una versión de una parte de `viejas`, devuelve s, e (las líneas viejas que
--- reescribe) y desde, hasta (las nuevas que van ahí). nil si no hay una coincidencia clara.
function M.reescribe(viejas, nuevas)
  local A, B = trozos(viejas), trozos(nuevas)
  if #A == 0 or #B == 0 then
    return nil
  end
  -- En una nota larga corregida casi todo es igual: lo igual del principio y del final se
  -- empareja de una vez y solo se compara a fondo lo que queda en medio
  local ini, cola = 0, 0
  while ini < math.min(#A, #B) and A[ini + 1].texto == B[ini + 1].texto do ini = ini + 1 end
  while cola < math.min(#A, #B) - ini and A[#A - cola].texto == B[#B - cola].texto do cola = cola + 1 end
  local na, nb = #A - ini - cola, #B - ini - cola
  if na * nb > 1000000 then
    return nil
  end
  -- Mejor emparejamiento en orden (como un diff, pero con trozos parecidos y no solo iguales)
  local T, P = {}, {}
  for i = 0, na do
    T[i], P[i] = {}, {}
    for j = 0, nb do T[i][j] = 0 end
  end
  for i = 1, na do
    for j = 1, nb do
      local p = parecido(A[ini + i], B[ini + j])
      P[i][j] = p
      local junto = p > 0 and T[i - 1][j - 1] + p * (A[ini + i].n + B[ini + j].n) or 0
      T[i][j] = math.max(T[i - 1][j], T[i][j - 1], junto)
    end
  end
  local pares, i, j = {}, na, nb
  while i > 0 and j > 0 do
    if P[i][j] > 0 and T[i][j] == T[i - 1][j - 1] + P[i][j] * (A[ini + i].n + B[ini + j].n) then
      pares[#pares + 1] = { ini + i, ini + j }
      i, j = i - 1, j - 1
    elseif T[i][j] == T[i - 1][j] then
      i = i - 1
    else
      j = j - 1
    end
  end
  for k = 1, ini do pares[#pares + 1] = { k, k } end
  for k = 0, cola - 1 do pares[#pares + 1] = { #A - k, #B - k } end
  table.sort(pares, function(x, y) return x[1] < y[1] end)
  if #pares == 0 then
    return nil
  end
  local a1, b1, a2, b2 = pares[1][1], pares[1][2], pares[#pares][1], pares[#pares][2]
  local en_a, en_b, con_texto = 0, 0, false
  for _, p in ipairs(pares) do
    en_a, en_b = en_a + A[p[1]].n, en_b + B[p[2]].n
    con_texto = con_texto or (not A[p[1]].titulo and A[p[1]].n >= 4)
  end
  -- El saludo («Aquí está el párrafo corregido:») no es parte de la nota
  local desde = 1
  if b1 == 2 and B[1].texto:match(":$") and not B[1].texto:find("\n") then
    desde = 2
  end
  local total_a, total_b = 0, 0
  for k = a1, a2 do total_a = total_a + A[k].n end
  for k = desde, #B do total_b = total_b + B[k].n end
  if not con_texto or en_a / total_a < 0.6 or en_b / total_b < 0.6 then
    return nil
  end
  -- Un título que cambió queda sin pareja: el de antes de lo emparejado es el mismo
  while b1 > desde and a1 > 1 and B[b1 - 1].titulo and A[a1 - 1].titulo do
    a1, b1 = a1 - 1, b1 - 1
  end
  return A[a1].s, A[a2].e, B[desde].s, B[b2].e
end

----------------------------------------------------------------------------------------------
-- Dónde va
----------------------------------------------------------------------------------------------

--- El bloque de código de la nota que contiene las líneas s..e, sin contar sus marcas.
local function dentro_de(bloques, s, e)
  return vim.iter(bloques):find(function(b) return s > b.ini and e < b.fin end)
end

--- Código que ya está en un bloque de la nota: actualiza ese bloque y nada fuera de él.
local function codigo_en_su_sitio(buf, lineas, bloques, c)
  for _, b in ipairs(bloques) do
    local s, nuevas = b.ini + 1, c.lineas
    -- Las opciones «#| label: …» se conservan si la respuesta no trae las suyas
    if not (nuevas[1] or ""):match("^#|") then
      while s < b.fin and lineas[s]:match("^#|") do s = s + 1 end
    end
    local x, y, hasta = require("config.ia_revision")
      .lineas_que_reescribe(buf, nuevas, c.cortado, vim.list_slice(lineas, s, b.fin - 1))
    if x then
      return s + x - 1, s + y - 1, c.cortado and vim.list_slice(nuevas, 1, hasta) or nuevas
    end
  end
end

--- Dónde cae la pieza: { modo = "reemplazar"|"insertar", s, e | fila, lineas, que, automatico }.
--- `automatico`: actualiza algo que ya estaba (lo único que se permite con una respuesta cortada).
---@param o { buf: integer, fila: integer, s?: integer, e?: integer, reemplazar?: boolean, forzar?: boolean }
function M.destino(p, o)
  local lineas = vim.api.nvim_buf_get_lines(o.buf, 0, -1, false)
  local bloques = bloques_de(lineas)
  local fila, con_seleccion = o.fila, o.s and not o.forzar

  if con_seleccion then
    if dentro_de(bloques, o.s, o.e) then
      if p.codigo then
        return { modo = "reemplazar", s = o.s, e = o.e, lineas = p.codigo.lineas, que = "código" }
      end
    else
      local viejas = vim.list_slice(lineas, o.s, o.e)
      local s, _, desde = M.reescribe(viejas, p.lineas)
      if s or p.explicito or o.reemplazar then
        local nuevas = vim.list_slice(p.lineas, desde or 1)
        if vacia(viejas[1]) then table.insert(nuevas, 1, "") end
        if #viejas > 1 and vacia(viejas[#viejas]) then nuevas[#nuevas + 1] = "" end
        return { modo = "reemplazar", s = o.s, e = o.e, lineas = nuevas, que = "texto" }
      end
    end
    -- Una explicación sobre lo seleccionado no lo reemplaza: va debajo
    fila = o.e
  elseif not o.forzar then
    if p.codigo then
      local s, e, nuevas = codigo_en_su_sitio(o.buf, lineas, bloques, p.codigo)
      if s then
        return { modo = "reemplazar", automatico = true, s = s, e = e, lineas = nuevas, que = "código" }
      end
    end
    local s, e, desde, hasta = M.reescribe(lineas, p.lineas)
    if s then
      return { modo = "reemplazar", automatico = true, s = s, e = e, que = "texto",
        lineas = vim.list_slice(p.lineas, desde, p.cortado and hasta or #p.lineas) }
    end
  end

  if not vim.iter(lineas):any(function(l) return not vacia(l) end) then
    return { modo = "reemplazar", s = 1, e = #lineas, lineas = p.lineas, que = "texto", nuevo = true }
  end
  local b = vim.iter(bloques):find(function(x) return fila >= x.ini and fila < x.fin end)
  if b and p.codigo then
    return { modo = "insertar", fila = fila, lineas = p.codigo.lineas, que = "código" }
  end
  -- Nunca parte el encabezado YAML, un bloque de código ni un párrafo
  fila = math.max(fila, fin_yaml(lineas))
  if b then
    fila = math.min(b.fin, #lineas)
  elseif fila > fin_yaml(lineas) and not vacia(lineas[fila]) and not lineas[fila]:match("^#+%s")
    and not vim.iter(bloques):any(function(x) return x.fin == fila end) then
    while lineas[fila + 1] and not vacia(lineas[fila + 1]) and not lineas[fila + 1]:match("^#+%s")
      and not lineas[fila + 1]:match("^%s*```") do
      fila = fila + 1
    end
  end
  local nuevas = vim.list_slice(p.lineas, 1)
  if fila > 0 and not vacia(lineas[fila]) then table.insert(nuevas, 1, "") end
  if lineas[fila + 1] and not vacia(lineas[fila + 1]) then nuevas[#nuevas + 1] = "" end
  return { modo = "insertar", fila = fila, lineas = nuevas, que = p.explicito and p.codigo and "código" or "texto" }
end

return M
