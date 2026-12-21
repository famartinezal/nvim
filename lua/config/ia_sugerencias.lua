-- Sugerencias de la IA sobre un texto que ya existe: verlas todas en el archivo y decidir una por
-- una, sin volver al chat (2026-12-21).
--
-- El chat pide a la IA que escriba cada sugerencia así (prompts/comun.lua, `cambios`):
--   ````cambio
--   <<<<<<< ANTES
--   texto actual, copiado tal cual
--   =======
--   texto propuesto
--   >>>>>>> DESPUÉS
--   ````
-- También reconoce «esto» → «esto otro», bloques Antes/Después y párrafos reescritos, si al menos
-- dos se encuentran en el archivo.
--   Chat:  Ctrl+y lleva una al texto · Ctrl+Enter las lleva todas.
--   Texto: con una abierta, Ctrl+Enter activa todas. Con todas activas, es la revisión de siempre:
--          Ctrl+y acepta, Ctrl+x rechaza, } { siguiente y anterior, Ctrl+Enter acepta lo que falte.
-- Dos sugerencias en la misma línea (un párrafo) o muy juntas no se podrían decidir por separado:
-- la segunda sale en otra tanda, al terminar la primera.

local M = {}

local function avisar(msg, nivel, extra)
  vim.notify(msg, nivel or vim.log.levels.INFO,
    vim.tbl_extend("force", { title = "IA: sugerencias", id = "ia_revision", timeout = 10000 }, extra or {}))
end

----------------------------------------------------------------------------------------------
-- Ubicar un texto en el archivo
----------------------------------------------------------------------------------------------

--- Dónde está `t` entre las posiciones a..b: s, e. nil si no está o si aparece más de una vez.
local function buscar(texto, t, a, b)
  t = vim.trim(t)
  if t == "" then
    return nil
  end
  local function unico(patron, literal)
    local s, e = texto:find(patron, a, literal)
    if not s or e > b then
      return nil
    end
    local s2, e2 = texto:find(patron, s + 1, literal)
    return s, e, s2 ~= nil and e2 <= b
  end
  local s, e, repetido = unico(t, true)
  if not s and #t < 4000 then
    -- La IA a veces une o parte renglones: se comparan las palabras, sin contar los espacios
    local ok, x, y, r = pcall(unico, (vim.pesc(t):gsub("%s+", "%%s+")), false)
    if ok then s, e, repetido = x, y, r end
  end
  if repetido then
    return nil, "repetido"
  end
  return s, e
end

--- Ubica una sugerencia. Devuelve { s, e, despues } o nil y el motivo.
local function ubicar(texto, c, a, b)
  local despues = vim.trim(c.despues)
  local antes = vim.trim(c.antes)
  if antes == despues then
    return nil, "igual"
  end
  -- «NDVI» → «NDVI (índice)»: ya aplicada, el original se seguiría encontrando dentro de ella
  if despues ~= "" and despues:find(antes, 1, true) and texto:find(despues, 1, true) then
    return nil, "aplicada"
  end
  local s, e = buscar(texto, antes, a, b)
  if not s then
    -- Un texto corto puede estar en el archivo por casualidad: no prueba que ya se aplicó
    if e ~= "repetido" and #despues >= 12 and texto:find(despues, 1, true) then
      return nil, "aplicada"
    end
    return nil, e or "no está"
  end
  -- Quitar líneas completas: se va también su salto de línea, y uno de los dos vacíos vecinos
  if despues == "" and (s == 1 or texto:sub(s - 1, s - 1) == "\n") and texto:sub(e + 1, e + 1) == "\n" then
    e = e + 1
    if (s == 1 or texto:sub(s - 2, s - 1) == "\n\n") and texto:sub(e + 1, e + 1) == "\n" then
      e = e + 1
    end
  end
  return { s = s, e = e, despues = despues }
end

--- Posiciones del texto que cubren las líneas s..e.
local function posiciones(lineas, s, e)
  local a = 1
  for i = 1, s - 1 do a = a + #lineas[i] + 1 end
  local b = a - 1
  for i = s, math.min(e, #lineas) do b = b + #lineas[i] + 1 end
  return a, b
end

----------------------------------------------------------------------------------------------
-- Leer las sugerencias de una respuesta
----------------------------------------------------------------------------------------------

local COMILLAS = { { "«", "»" }, { "“", "”" }, { '"', '"' }, { "`", "`" } }
local FLECHAS = { "→", "%->", "=>", "por" }

--- Bloque ````cambio → { antes, despues }. nil si no tiene esa forma o quedó cortado.
local function leer_cambio(b)
  local parte, antes, despues = nil, {}, {}
  for _, l in ipairs(b.lineas) do
    if b.sangria and b.sangria ~= "" and vim.startswith(l, b.sangria) then
      l = l:sub(#b.sangria + 1)
    end
    if not parte and l:match("^<<<<<<<") then
      parte = antes
    elseif parte == antes and l:match("^=======%s*$") then
      parte = despues
    elseif parte == despues and l:match("^>>>>>>>") then
      return { antes = table.concat(antes, "\n"), despues = table.concat(despues, "\n"), ini = b.ini, fin = b.fin }
    elseif parte then
      parte[#parte + 1] = l
    end
  end
end

function M.es_cambio(b)
  return (b.lang or ""):lower() == "cambio" or leer_cambio(b) ~= nil
end

--- Sugerencias de la respuesta `r` ({ lineas, ini, fin, bloques }) que sirven para ese archivo.
--- El segundo valor dice si venían en el formato pedido.
---@return table[], boolean
function M.leer(r, buf)
  local res = {}
  for _, b in ipairs(r.bloques) do
    local c = leer_cambio(b)
    if c then res[#res + 1] = c end
  end
  if #res > 0 or vim.iter(r.bloques):any(M.es_cambio) then
    return res, true
  end

  local lineas = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local texto = table.concat(lineas, "\n") .. "\n"
  local function agregar(antes, despues, ini, fin)
    if #vim.trim(antes) >= 3 and ubicar(texto, { antes = antes, despues = despues }, 1, #texto) then
      res[#res + 1] = { antes = antes, despues = despues, ini = ini, fin = fin }
      return true
    end
  end
  -- Bloques: Antes / Después, o un párrafo de la nota reescrito
  local ocupada, nota = {}, require("config.ia_texto")
  local i = 1
  while i <= #r.bloques do
    local b, sig = r.bloques[i], r.bloques[i + 1]
    for k = b.ini, b.fin do ocupada[k] = true end
    if not b.cortado then
      local antes = table.concat(b.lineas, "\n")
      local entre = sig and not sig.cortado and table.concat(r.lineas, "\n", b.fin + 1, sig.ini - 1):lower() or ""
      if entre:find("despu") or entre:find("propuest") or entre:find("sugerid") or entre:find("corregid") or entre:find("nuev") then
        if agregar(antes, table.concat(sig.lineas, "\n"), b.ini, sig.fin) then
          for k = sig.ini, sig.fin do ocupada[k] = true end
          i = i + 1
        end
      elseif nota.es_texto(buf) then
        local s, e, desde = nota.reescribe(lineas, b.lineas)
        if s then
          agregar(table.concat(lineas, "\n", s, e), table.concat(b.lineas, "\n", desde), b.ini, b.fin)
        end
      end
    end
    i = i + 1
  end
  -- «esto» → «esto otro», en el texto de la respuesta
  for n = r.ini, r.fin do
    local l = r.lineas[n]
    if not ocupada[n] then
      for _, q in ipairs(COMILLAS) do
        for _, f in ipairs(FLECHAS) do
          for antes, despues in l:gmatch(q[1] .. "(.-)" .. q[2] .. "[%*_%s]*" .. f .. "[%*_%s]*" .. q[1] .. "(.-)" .. q[2]) do
            agregar(antes, despues, n, n)
          end
        end
      end
    end
  end
  table.sort(res, function(x, y) return x.ini < y.ini end)
  -- Una sola podría ser casualidad (una explicación con un ejemplo): entonces no son sugerencias
  return #res >= 2 and res or {}, false
end

--- Línea del archivo donde está una sugerencia, o nil.
function M.linea(buf, c)
  local texto = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n") .. "\n"
  local u = ubicar(texto, c, 1, #texto)
  return u and select(2, texto:sub(1, u.s - 1):gsub("\n", "")) + 1
end

----------------------------------------------------------------------------------------------
-- Mostrarlas en el archivo
----------------------------------------------------------------------------------------------

local function ayuda(textos)
  local ancho = vim.api.nvim_win_get_width(0) - 16
  for _, t in ipairs(textos) do
    if vim.fn.strdisplaywidth(t) <= ancho then
      return t
    end
  end
  return textos[#textos]
end

local function plural(n)
  return n == 1 and "1 sugerencia" or (n .. " sugerencias")
end

--- Abre la revisión con las sugerencias de `lista`. `solo`: muestra primero esa, y Ctrl+Enter
--- activa las demás.
---@param o { buf: integer, win?: integer, lista: table[], solo?: table, s?: integer, e?: integer, origen: string, volver?: string, al_terminar?: fun(s: integer, e: integer), siguiente?: boolean }
function M.abrir(o)
  local lineas = vim.api.nvim_buf_get_lines(o.buf, 0, -1, false)
  local texto = table.concat(lineas, "\n") .. "\n"
  local a, b = 1, #texto
  if o.s then
    a, b = posiciones(lineas, o.s, o.e)
  end

  local puestas, sin_sitio = {}, 0
  for _, c in ipairs(o.lista) do
    local u, motivo = ubicar(texto, c, a, b)
    if u then
      u.c = c
      puestas[#puestas + 1] = u
    elseif motivo ~= "aplicada" and motivo ~= "igual" then
      sin_sitio = sin_sitio + 1
    end
  end
  local falta = sin_sitio > 0 and ("\n⚠ %s sin ubicar: el texto original no está%s o aparece varias veces. Mírala%s en el chat%s.")
    :format(plural(sin_sitio), o.s and " en la selección" or "", sin_sitio == 1 and "" or "s",
      o.volver and (" (" .. o.volver .. ")") or "") or ""
  if #puestas == 0 then
    if o.siguiente then
      return avisar("✓ No quedan sugerencias por revisar.\n:w guarda" .. falta)
    end
    return avisar(sin_sitio == 0 and "Esas sugerencias ya están aplicadas." or vim.trim(falta), vim.log.levels.WARN)
  end
  table.sort(puestas, function(x, y) return x.s < y.s end)

  local function armar(us)
    local nuevo, desde = {}, 1
    for _, u in ipairs(us) do
      nuevo[#nuevo + 1] = texto:sub(desde, u.s - 1)
      nuevo[#nuevo + 1] = u.despues
      desde = u.e + 1
    end
    nuevo[#nuevo + 1] = texto:sub(desde)
    return vim.split((table.concat(nuevo):gsub("\n$", "")), "\n", { plain = true })
  end

  -- Una sola, o todas las que se pueden decidir por separado. Eso lo dice el mismo diff que usa la
  -- revisión: si al agregar una no aparece un bloque nuevo, quedó unida a la anterior y va después.
  require("lazy").load({ plugins = { "codecompanion.nvim" } })
  local function bloques(us)
    local ok, d = pcall(function()
      return require("codecompanion.diff").create({ bufnr = o.buf, ft = vim.bo[o.buf].filetype, from_lines = lineas,
        to_lines = armar(us), inline = true })
    end)
    return ok and #d.hunks or 0
  end
  local ahora, despues_de, n = {}, {}, 0
  local solo = o.solo and vim.iter(puestas):find(function(u) return u.c == o.solo end)
  for _, u in ipairs(puestas) do
    local entra = u == solo
    if not solo and (#ahora == 0 or u.s > ahora[#ahora].e) then
      ahora[#ahora + 1] = u
      local con_ella = bloques(ahora)
      entra = #ahora == 1 or con_ella > n
      if entra then n = con_ella end
      ahora[#ahora] = nil
    end
    table.insert(entra and ahora or despues_de, entra and u or u.c)
  end
  local despues = armar(ahora)

  -- La selección crece o se encoge lo mismo que el archivo: todo cambia dentro de ella
  local function seguir(lista, sola)
    local crece = vim.api.nvim_buf_line_count(o.buf) - #lineas
    M.abrir(vim.tbl_extend("force", o, { lista = lista, siguiente = true, e = o.s and o.e + crece or nil,
      solo = sola or false }))
  end
  local quedan = #despues_de
  local ui = require("config.ia_revision").revisar({
    buf = o.buf, win = o.win, antes = lineas, despues = despues, origen = o.origen,
    banner = function()
      return solo and quedan > 0 and ayuda({
        ("Ctrl+y acepta · Ctrl+x rechaza · Ctrl+Enter muestra las %d sugerencias · Esc salir"):format(#puestas),
        ("Ctrl+y sí · Ctrl+x no · Ctrl+Enter ver las %d · Esc salir"):format(#puestas),
        ("Ctrl+Enter ver las %d · ? más"):format(#puestas),
      }) or nil
    end,
    aviso = (solo and quedan > 0
        and ("Esta es 1 de %s. Ctrl+Enter las muestra todas aquí, para decidir una por una."):format(plural(#puestas))
      or ("%s en el texto%s.\n} siguiente · Ctrl+y acepta · Ctrl+x rechaza · u deshace\nCtrl+Enter acepta las que falten · Esc termina")
        :format(plural(#ahora), quedan > 0 and (" (y %d más después)"):format(quedan) or "")) .. falta,
    activar = solo and quedan > 0 and function() seguir(vim.tbl_map(function(u) return u.c end, puestas)) end or nil,
    al_cerrar = function(descartado, cambio)
      if not descartado and quedan > 0 then
        return seguir(despues_de)
      end
      if o.al_terminar then
        o.al_terminar(o.s, o.e and o.e + vim.api.nvim_buf_line_count(o.buf) - #lineas)
      end
      if descartado and quedan > 0 then
        return avisar(("Terminaste la revisión. Sin ver: %s%s."):format(plural(quedan),
          o.volver and (" (" .. o.volver .. " vuelve al chat)") or ""))
      end
      avisar((cambio or o.siguiente) and "✓ Terminaste las sugerencias.\nu deshace · :w guarda (aún sin guardar)"
        or "No aceptaste ninguna sugerencia: el texto quedó como estaba.")
    end,
  })
  return ui
end

return M
