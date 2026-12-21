-- Pasar el código de la respuesta del chat de IA al archivo, sin guardarlo ni usar el
-- portapapeles. Antes eran 5 pasos (Esc, cursor en el bloque, gy, volver, "+p).
--
-- Dentro del chat (CodeCompanion), en modo normal. Son las mismas teclas del chat de Copilot
-- (2026-12-21; antes aquí solo servía gp, y sin selección el código se escribía sin preguntar):
--   Ctrl+y      lleva al archivo el bloque bajo el cursor (o el último de la IA) y abre la
--               REVISIÓN: Ctrl+y acepta un bloque, Ctrl+x lo rechaza, Ctrl+Enter acepta todo
--               y Esc nada (config/ia_revision.lua). Si enviaste una selección al chat,
--               cambia solo esas líneas. Si no, y el bloque es una versión de código que ya
--               está en el archivo (p. ej. con comentarios), lo actualiza en su sitio; si es
--               código nuevo, lo inserta debajo del cursor. gp es igual.
--               En visual, lleva solo las líneas seleccionadas del chat.
--   Ctrl+Enter  sobre un bloque de la IA, o con tu mensaje vacío, hace lo mismo; si escribiste
--               algo, lo envía.
--   gP          lo inserta siempre debajo del cursor (ignora la selección enviada).
-- Desde el archivo, sin abrir el chat:
--   <leader>ay  trae aquí el último bloque del chat (en visual, reemplaza lo seleccionado).
-- Si la respuesta trae sugerencias sobre el texto (bloques ````cambio), Ctrl+y lleva la del cursor
-- y Ctrl+Enter las lleva todas, para decidir una por una en el archivo (config/ia_sugerencias.lua).
-- Si el destino es Markdown o Quarto, va la respuesta completa, con texto y marcas ```, o solo el
-- bloque del cursor (config/ia_texto.lua).
-- Las teclas del chat se asignan en plugins/codecompanion.lua, así salen también en su menú `?`.
--
-- Ayudas visuales: encima del código que se llevaría Ctrl+y se lee qué va a pasar, y el
-- pie del chat lista las teclas. El archivo queda modificado pero sin guardar: `u` deshace.

local M = {}

local ns_pista = vim.api.nvim_create_namespace("ia_aplicar_pista")
local ns_marca = vim.api.nvim_create_namespace("ia_aplicar_marca")

local ORIGEN, VOLVER = "CodeCompanion", "<leader>aq"

local origen = nil -- último archivo normal que visitaste: { win, buf }
local seleccion = nil -- selección enviada al chat: { buf, id } (se mueve si editas el archivo)

local function avisar(msg, nivel, extra)
  vim.notify(msg, nivel or vim.log.levels.INFO,
    vim.tbl_extend("force", { title = "IA", id = "ia_aplicar" }, extra or {}))
end

local function es_archivo(win)
  if not (win and vim.api.nvim_win_is_valid(win)) then
    return false
  end
  if vim.api.nvim_win_get_config(win).relative ~= "" then
    return false
  end
  return vim.bo[vim.api.nvim_win_get_buf(win)].buftype == ""
end

local function nombre_de(buf)
  local n = vim.api.nvim_buf_get_name(buf)
  return n == "" and "[sin nombre]" or vim.fs.basename(n)
end

--- Recuerda la selección que se envía al chat. Es una marca que se mueve con el texto,
--- así que sigue bien aunque agregues o quites líneas arriba antes de aplicar.
function M.recordar_seleccion(buf, desde, hasta)
  M.olvidar_seleccion()
  local ultima = vim.api.nvim_buf_get_lines(buf, hasta - 1, hasta, false)[1] or ""
  local ok, id = pcall(vim.api.nvim_buf_set_extmark, buf, ns_marca, desde - 1, 0, {
    end_row = hasta - 1, end_col = #ultima, strict = false, invalidate = true,
  })
  if ok then
    seleccion = { buf = buf, id = id }
  end
end

function M.olvidar_seleccion()
  if seleccion and vim.api.nvim_buf_is_valid(seleccion.buf) then
    pcall(vim.api.nvim_buf_del_extmark, seleccion.buf, ns_marca, seleccion.id)
  end
  seleccion = nil
end

--- Líneas (1-based) que cubre la selección guardada, o nil si ya no existe.
local function rango_guardado()
  if not (seleccion and vim.api.nvim_buf_is_valid(seleccion.buf)) then
    return nil
  end
  local m = vim.api.nvim_buf_get_extmark_by_id(seleccion.buf, ns_marca, seleccion.id, { details = true })
  if not m or #m == 0 or (m[3] and m[3].invalid) then
    return nil
  end
  local ini, fin = m[1] + 1, (m[3].end_row or m[1]) + 1
  fin = math.min(fin, vim.api.nvim_buf_line_count(seleccion.buf))
  return seleccion.buf, ini, math.max(ini, fin)
end

--- Recorre el chat: sus bloques de código (```…```), cada uno con el mensaje al que pertenece
--- y si es de la IA, y el último mensaje. Los encabezados son los de `roles`
--- (plugins/codecompanion.lua): «## Yo» y «## IA (…)». Al final devuelve todos los mensajes.
local function leer_chat(buf)
  local lineas = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local res, abierto, de = {}, nil, {}
  local mensaje = { num = 0, ia = false, ini = 0 }
  local mensajes = {}
  -- Respuesta cortada: el bloque quedó sin su ``` final. Llega hasta el mensaje siguiente o el
  -- final del chat, sin su última línea, que suele estar a medias.
  local function cerrar_cortado(hasta)
    while hasta > abierto.ini and not lineas[hasta]:find("%S") do
      hasta = hasta - 1
    end
    abierto.fin, abierto.cortado = hasta, true
    abierto.lineas = vim.list_slice(lineas, abierto.ini + 1, hasta - 1)
    res[#res + 1] = abierto
    abierto = nil
  end
  for i, l in ipairs(lineas) do
    if abierto and abierto.ia and l:match("^## Yo%s*$") then
      cerrar_cortado(i - 1)
    end
    local cerca, resto = l:match("^%s*(`+)(.*)$")
    if cerca and #cerca >= 3 and not resto:find("`", 1, true) then
      if not abierto then
        abierto = { ini = i, n = #cerca, ia = mensaje.ia, mensaje = mensaje.num, anidados = 0,
          lang = vim.trim(resto), sangria = l:match("^%s*") }
        abierto.doc = abierto.lang:lower() == "cambio" or require("config.ia_texto").es_documento(abierto)
      elseif abierto.doc and #cerca >= abierto.n and vim.trim(resto) ~= "" then
        -- Un ```r dentro de un ```markdown: su cierre no es el del bloque de afuera
        abierto.anidados = abierto.anidados + 1
      elseif abierto.anidados > 0 and #cerca >= abierto.n then
        abierto.anidados = abierto.anidados - 1
      elseif #cerca >= abierto.n and vim.trim(resto) == "" then
        abierto.fin = i
        abierto.lineas = vim.list_slice(lineas, abierto.ini + 1, i - 1)
        res[#res + 1] = abierto
        abierto = nil
      end
    elseif not abierto and (l:match("^## Yo%s*$") or l:match("^## IA %(")) then
      mensaje = { num = mensaje.num + 1, ia = l:match("^## IA") ~= nil, ini = i }
      mensajes[#mensajes + 1] = mensaje
    end
    de[i] = mensaje.num
  end
  if abierto and abierto.ia then
    cerrar_cortado(#lineas)
  end
  for i, m in ipairs(mensajes) do
    m.fin = mensajes[i + 1] and mensajes[i + 1].ini - 1 or #lineas
  end
  return res, mensaje, lineas, de, mensajes
end

--- Bloque que se llevaría Ctrl+y: el del cursor; si no hay, el más cercano hacia arriba de
--- esa misma respuesta (o su primero); y si no, el último que escribió la IA.
--- El segundo valor dice si el cursor está dentro del bloque.
local function elegir_bloque(buf, fila)
  local todos, _, _, de = leer_chat(buf)
  local ultimo, arriba = nil, nil
  for _, b in ipairs(todos) do
    if fila and fila >= b.ini and fila <= b.fin then
      return b, true
    end
    if b.ia then
      ultimo = b
      if fila and b.ini <= fila then
        arriba = b
      end
    end
  end
  if fila then
    if arriba and arriba.mensaje == de[fila] then
      return arriba, false
    end
    for _, b in ipairs(todos) do
      if b.ia and b.mensaje == de[fila] then
        return b, false
      end
    end
  end
  return ultimo, false
end

--- La respuesta donde está el cursor (desde tu mensaje, la anterior; sin `fila`, la última), sin el
--- razonamiento: { lineas, ini, fin, bloques, solo }. `solo` es el bloque del cursor.
local function elegir_respuesta(buf, fila)
  local todos, _, lineas, _, mensajes = leer_chat(buf)
  local respuesta
  for _, m in ipairs(mensajes) do
    if m.ia and (not fila or m.ini <= fila or not respuesta) then
      respuesta = m
    end
  end
  if not respuesta then
    return nil
  end
  local r = { lineas = lineas, ini = respuesta.ini + 1, fin = respuesta.fin }
  -- El razonamiento de la IA no es parte de la respuesta
  local razona
  for i = r.ini, r.fin do
    if lineas[i] == "### Reasoning" then
      razona = true
    elseif razona and lineas[i] == "### Response" then
      r.ini, razona = i + 1, false
    end
  end
  if razona then
    return nil
  end
  r.bloques = vim.tbl_filter(function(b) return b.mensaje == respuesta.num and b.ini >= r.ini end, todos)
  r.solo = fila and vim.iter(todos):find(function(b) return fila >= b.ini and fila <= b.fin end) or nil
  while r.ini < r.fin and not lineas[r.ini]:find("%S") do r.ini = r.ini + 1 end
  return r
end

--- Lo que se llevaría a una nota Markdown o Quarto: el bloque del cursor o, si no está en uno, la
--- respuesta completa donde está (desde tu mensaje, la anterior). Sin `fila`, la última.
local function elegir_texto(buf, fila, destino_buf)
  local r = elegir_respuesta(buf, fila)
  return r and require("config.ia_texto").pieza(r, destino_buf)
end

--- ¿Tu mensaje está sin escribir? El contexto que agrega el chat («> Context:») no cuenta.
local function mensaje_vacio(buf)
  local _, mensaje, lineas = leer_chat(buf)
  if mensaje.ia or mensaje.num == 0 then
    return false
  end
  for i = mensaje.ini + 1, #lineas do
    local l = lineas[i]
    if l:find("%S") and not l:match("^> Context:") and not l:match("^> %- ") then
      return false
    end
  end
  return true
end

--- Si el bloque es una versión de código que ya está en ese archivo (p. ej. con comentarios),
--- el cambio va en esas mismas líneas. nil si es código nuevo.
local function en_su_sitio(buf, win, b)
  local s, e, hasta = require("config.ia_revision").lineas_que_reescribe(buf, b.lineas, b.cortado)
  if not s then
    return nil
  end
  return {
    buf = buf, win = win, modo = "reemplazar", automatico = true, s = s, e = e,
    lineas = b.cortado and vim.list_slice(b.lineas, 1, hasta) or nil,
    texto = ("actualiza las líneas %d–%d de %s"):format(s, e, nombre_de(buf)),
  }
end

--- Dónde caería el bloque `b`. `forzar_insertar` ignora la selección enviada al chat.
--- Devuelve { buf, win, modo = "reemplazar"|"insertar", s, e | fila, texto }.
local function destino(forzar_insertar, b)
  if not forzar_insertar then
    local buf, s, e = rango_guardado()
    if buf then
      return {
        buf = buf, modo = "reemplazar", s = s, e = e,
        win = origen and origen.buf == buf and origen.win or nil,
        texto = ("cambia las líneas %d–%d de %s"):format(s, e, nombre_de(buf)),
      }
    end
  end
  if origen and vim.api.nvim_buf_is_valid(origen.buf) then
    -- Su ventana, o cualquier otra que muestre ese archivo; sin ninguna, al final
    local win = origen.win
    if not (es_archivo(win) and vim.api.nvim_win_get_buf(win) == origen.buf) then
      win = nil
      for _, w in ipairs(vim.fn.win_findbuf(origen.buf)) do
        if es_archivo(w) then
          win = w
          break
        end
      end
    end
    local sitio = not forzar_insertar and b and en_su_sitio(origen.buf, win, b)
    if sitio then
      return sitio
    end
    local fila = win and vim.api.nvim_win_get_cursor(win)[1] or vim.api.nvim_buf_line_count(origen.buf)
    return {
      buf = origen.buf, win = win, modo = "insertar", fila = fila,
      texto = ("debajo de la línea %d de %s"):format(fila, nombre_de(origen.buf)),
    }
  end
  return nil
end

-- La pista se recalcula cada vez que mueves el cursor: si nada cambió, se reutiliza el resultado
local guardado = {}

--- Pieza y destino cuando el archivo es Markdown o Quarto. nil, nil, false si no lo es.
local function para_nota(chat_buf, fila, forzar)
  local sel_buf, s, e = rango_guardado()
  if forzar then
    sel_buf, s, e = nil, nil, nil
  end
  local base = destino(true)
  local buf = sel_buf or (base and base.buf)
  if not (buf and require("config.ia_texto").es_texto(buf)) then
    return nil, nil, false
  end
  local win = base and base.buf == buf and base.win or nil
  local cursor = base and base.buf == buf and base.fila or vim.api.nvim_buf_line_count(buf)
  local clave = table.concat({ chat_buf, vim.api.nvim_buf_get_changedtick(chat_buf), fila, tostring(forzar), buf,
    vim.api.nvim_buf_get_changedtick(buf), s or 0, e or 0, cursor }, ":")
  if guardado.clave == clave then
    return guardado.pieza, guardado.d, true
  end
  local p = elegir_texto(chat_buf, fila, buf)
  local d = p and require("config.ia_texto").destino(p, { buf = buf, fila = cursor, s = s, e = e, forzar = forzar })
  if d then
    d.buf, d.win = buf, win
    d.texto = d.nuevo and ("pone el texto en %s"):format(nombre_de(buf))
      or d.modo == "reemplazar" and ("actualiza las líneas %d–%d de %s"):format(d.s, d.e, nombre_de(buf))
      or ("pone el %s después de la línea %d de %s"):format(d.que, d.fila, nombre_de(buf))
  end
  guardado = { clave = clave, pieza = p, d = d }
  return p, d, true
end

local guardadas = {}

--- Sugerencias de la respuesta para el archivo: { lista, formal, buf, win, s, e, actual }. `actual`
--- es la del cursor. nil si la respuesta no trae.
local function sugerencias(chat_buf, fila, archivo)
  local sel_buf, s, e = rango_guardado()
  local base = not archivo and destino(true) or nil
  local buf = archivo or sel_buf or (base and base.buf)
  if not buf then
    return nil
  end
  if sel_buf ~= buf then
    s, e = nil, nil
  end
  local clave = table.concat({ chat_buf, vim.api.nvim_buf_get_changedtick(chat_buf), fila or 0, buf,
    vim.api.nvim_buf_get_changedtick(buf) }, ":")
  if guardadas.clave ~= clave then
    guardadas = { clave = clave }
    local r = elegir_respuesta(chat_buf, fila)
    if r then
      guardadas.lista, guardadas.formal = require("config.ia_sugerencias").leer(r, buf)
      -- Sobre un bloque que no es sugerencia, mandan las reglas de siempre
      guardadas.otro = r.solo and not vim.iter(guardadas.lista):any(function(c) return fila >= c.ini and fila <= c.fin end)
    end
  end
  local g = guardadas
  if not g.lista or g.otro or (#g.lista == 0 and not g.formal) then
    return nil
  end
  local actual = fila and vim.iter(g.lista):find(function(c) return fila >= c.ini and fila <= c.fin end) or nil
  return { lista = g.lista, formal = g.formal, buf = buf, win = base and base.buf == buf and base.win or nil,
    s = s, e = e, actual = actual }
end

--- Las muestra en el archivo: todas, o primero una (y ahí Ctrl+Enter muestra las demás).
local function mostrar_sugerencias(g, todas)
  if #g.lista == 0 then
    return avisar("Las sugerencias llegaron incompletas. Escribe en el chat: repite los cambios completos", vim.log.levels.WARN)
  end
  local S = require("config.ia_sugerencias")
  local solo
  if not todas then
    solo = g.actual or vim.iter(g.lista):find(function(c) return S.linea(g.buf, c) ~= nil end)
  end
  S.abrir({
    buf = g.buf, win = g.win, lista = g.lista, solo = solo, s = g.s, e = g.e, origen = ORIGEN, volver = VOLVER,
    al_terminar = function(s, e)
      if s and e and e >= s then M.recordar_seleccion(g.buf, s, e) end
    end,
  })
end

local function ocultar_chat(chat_buf)
  local ok, chat = pcall(function() return require("codecompanion").buf_get_chat(chat_buf) end)
  if ok and chat and chat.ui and chat.ui.hide then
    if pcall(chat.ui.hide, chat.ui) then
      return
    end
  end
  for _, w in ipairs(vim.fn.win_findbuf(chat_buf)) do
    if vim.api.nvim_win_get_config(w).relative ~= "" then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
end

--- Reemplazar la selección: se revisa parte por parte en el archivo (config/ia_revision.lua)
--- y solo cambia lo que apruebes, dentro de las líneas seleccionadas.
local function revisar_reemplazo(d, lineas)
  local total_antes = vim.api.nvim_buf_line_count(d.buf)
  require("config.ia_revision").reemplazar({
    buf = d.buf, win = d.win, s = d.s, e = d.e, lineas = lineas, origen = ORIGEN, volver = VOLVER,
    al_terminar = not d.automatico and not d.nuevo and function(final)
      -- La selección pasa a cubrir el texto que quedó, para aplicar otra respuesta encima.
      -- Solo cambió lo de adentro, así que su final se corre lo mismo que el archivo.
      local fin = d.e + #final - total_antes
      if fin >= d.s then
        M.recordar_seleccion(d.buf, d.s, fin)
      else
        M.olvidar_seleccion()
      end
    end or nil,
  })
end

--- Código al que le falta el final: solo se puede usar si actualiza líneas que ya existen (las
--- demás no se tocan). En otro caso borraría o dejaría a medias el código. true si se detuvo.
local function parar_si_cortado(b, d)
  if not b.cortado then
    return false
  end
  if d and d.automatico then
    vim.schedule(function()
      avisar(("⚠ La respuesta se cortó: reviso solo hasta la línea %d y no toco el resto.\n"
        .. "Después vuelve al chat (<leader>aq) y escribe: continúa desde donde quedaste"):format(d.e),
        vim.log.levels.WARN, { timeout = 12000 })
    end)
    return false
  end
  avisar("⚠ La respuesta se cortó y el código está incompleto: no lo llevo al archivo.\n"
    .. "Escribe en el chat: repite el código completo", vim.log.levels.WARN, { timeout = 10000 })
  return true
end

--- Abre la revisión del cambio en el archivo: nada queda escrito hasta que lo aceptes.
local function revisar(d, lineas)
  lineas = d.lineas or lineas
  if d.modo == "reemplazar" then
    return revisar_reemplazo(d, lineas)
  end
  require("config.ia_revision").insertar({
    buf = d.buf, win = d.win, fila = d.fila, lineas = lineas, origen = ORIGEN, volver = VOLVER,
  })
end

--- Igual que llevar(), con una pieza para Markdown o Quarto.
local function llevar_a_nota(p, d)
  if not p then
    return avisar("La IA aún no ha respondido nada en este chat.", vim.log.levels.WARN)
  end
  if parar_si_cortado(p, d) then
    return
  end
  ocultar_chat(vim.api.nvim_get_current_buf())
  revisar(d, d.lineas)
end

--- Cierra el chat y abre en el archivo la revisión de ese bloque.
local function llevar(b, forzar_insertar)
  local chat_buf = vim.api.nvim_get_current_buf()
  local d = destino(forzar_insertar, b)
  if not d then
    return avisar("No sé a qué archivo pasarlo: abre uno, ponte donde quieras el código y vuelve al chat.",
      vim.log.levels.WARN)
  end
  if parar_si_cortado(b, d) then
    return
  end
  ocultar_chat(chat_buf)
  revisar(d, b.lineas)
end

--- Desde el chat (Ctrl+y, gp, gP): lleva al archivo el bloque bajo el cursor, o el último.
function M.aplicar(forzar_insertar, todas)
  local g = sugerencias(vim.api.nvim_get_current_buf(), vim.api.nvim_win_get_cursor(0)[1])
  if g and (not forzar_insertar or g.formal) then
    ocultar_chat(vim.api.nvim_get_current_buf())
    return mostrar_sugerencias(g, todas)
  end
  local p, d, es_nota = para_nota(vim.api.nvim_get_current_buf(), vim.api.nvim_win_get_cursor(0)[1], forzar_insertar == true)
  if es_nota then
    return llevar_a_nota(p, d)
  end
  local b = elegir_bloque(vim.api.nvim_get_current_buf(), vim.api.nvim_win_get_cursor(0)[1])
  if not b then
    return avisar("La IA aún no ha escrito ningún bloque de código en este chat.", vim.log.levels.WARN)
  end
  llevar(b, forzar_insertar)
end

--- Desde el chat, en visual (Ctrl+y): lleva solo las líneas seleccionadas, debajo del cursor
--- del archivo, igual que en el chat de Copilot.
function M.aplicar_seleccionado()
  local s, e = vim.fn.line("v"), vim.fn.line(".")
  if s > e then s, e = e, s end
  local lineas = vim.api.nvim_buf_get_lines(0, s - 1, e, false)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
  local base, texto = destino(true), require("config.ia_texto")
  if base and texto.es_texto(base.buf) then
    -- Líneas de un bloque de código del chat: en la nota necesitan sus marcas
    local b = vim.iter((leer_chat(vim.api.nvim_get_current_buf()))):find(function(x) return s > x.ini and e < x.fin end)
    local solo = b and { lineas = lineas, lang = b.lang, sangria = "", ini = s } or nil
    local p = texto.pieza({ lineas = lineas, ini = 1, fin = #lineas, bloques = {}, solo = solo }, base.buf)
    if not p then
      return avisar("No seleccionaste texto.", vim.log.levels.WARN)
    end
    local d = texto.destino(p, { buf = base.buf, fila = base.fila, forzar = true })
    d.buf, d.win = base.buf, base.win
    return llevar_a_nota(p, d)
  end
  llevar({ lineas = lineas }, true)
end

--- Ctrl+Enter en el chat. Escribiendo (modo insertar) siempre envía. En modo normal, sobre un
--- bloque de la IA lo lleva a revisión; también con tu mensaje vacío, porque ahí queda el
--- cursor al terminar la respuesta y no habría nada que enviar.
function M.enviar_o_aplicar(chat)
  local buf = vim.api.nvim_get_current_buf()
  if buf == chat.bufnr and vim.fn.mode() == "n" then
    local fila = vim.api.nvim_win_get_cursor(0)[1]
    local g = sugerencias(buf, fila)
    if g and (g.actual or mensaje_vacio(buf)) then
      return M.aplicar(false, true)
    end
    local p, _, es_nota = para_nota(buf, fila, false)
    if es_nota then
      local _, dentro = elegir_bloque(buf, fila)
      if p and (dentro or mensaje_vacio(buf)) then
        return M.aplicar(false)
      end
      return require("codecompanion.interactions.chat.keymaps").send.callback(chat)
    end
    local b, dentro = elegir_bloque(buf, vim.api.nvim_win_get_cursor(0)[1])
    if b and b.ia and (dentro or mensaje_vacio(buf)) then
      return M.aplicar(false)
    end
  end
  return require("codecompanion.interactions.chat.keymaps").send.callback(chat)
end

--- Desde el archivo, sin abrir el chat: trae el último bloque del último chat y lo revisa.
--- En visual reemplaza lo seleccionado; en normal lo inserta debajo del cursor.
function M.pegar_ultimo(visual)
  local ok, chat = pcall(function() return require("codecompanion").last_chat() end)
  if not (ok and chat and chat.bufnr and vim.api.nvim_buf_is_valid(chat.bufnr)) then
    return avisar("Aún no hay ningún chat con código. Abre uno con <leader>aq.", vim.log.levels.WARN)
  end
  local actual, texto = vim.api.nvim_get_current_buf(), require("config.ia_texto")
  local g = sugerencias(chat.bufnr, nil, actual)
  if g then
    g.win = vim.api.nvim_get_current_win()
    if visual then
      g.s, g.e = vim.fn.line("v"), vim.fn.line(".")
      if g.s > g.e then g.s, g.e = g.e, g.s end
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
    end
    return mostrar_sugerencias(g, true)
  end
  if texto.es_texto(actual) then
    local p = elegir_texto(chat.bufnr, nil, actual)
    if not p then
      return avisar("En el último chat la IA aún no ha respondido.", vim.log.levels.WARN)
    end
    local s, e
    if visual then
      s, e = vim.fn.line("v"), vim.fn.line(".")
      if s > e then s, e = e, s end
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
    end
    local win = vim.api.nvim_get_current_win()
    local d = texto.destino(p, { buf = actual, fila = vim.api.nvim_win_get_cursor(win)[1], s = s, e = e, reemplazar = visual })
    d.buf, d.win = actual, win
    if not parar_si_cortado(p, d) then
      revisar(d, d.lineas)
    end
    return
  end
  local b = elegir_bloque(chat.bufnr, nil)
  if not b then
    return avisar("En el último chat la IA no escribió ningún bloque de código.", vim.log.levels.WARN)
  end
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_get_current_buf()
  local d
  if visual then
    local s, e = vim.fn.line("v"), vim.fn.line(".")
    if s > e then s, e = e, s end
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
    d = { buf = buf, win = win, modo = "reemplazar", s = s, e = e }
  else
    d = en_su_sitio(buf, win, b)
      or { buf = buf, win = win, modo = "insertar", fila = vim.api.nvim_win_get_cursor(win)[1] }
  end
  if not parar_si_cortado(b, d) then
    revisar(d, b.lineas)
  end
end

--- El primer texto que quepa en `ancho` columnas (o el último, si ninguno cabe).
local function que_quepa(ancho, textos)
  for _, t in ipairs(textos) do
    if vim.fn.strdisplaywidth(t) <= ancho then
      return t
    end
  end
  return textos[#textos]
end

--- Pista encima del código que se llevaría Ctrl+y: qué va a pasar. Va en una línea propia: el
--- chat oculta las líneas ```, y escrita en ellas no se veía (2026-12-21).
local function pista(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  vim.api.nvim_buf_clear_namespace(buf, ns_pista, 0, -1)
  local win = vim.fn.bufwinid(buf)
  if win == -1 or vim.api.nvim_get_current_buf() ~= buf then
    return
  end
  local fila = vim.api.nvim_win_get_cursor(win)[1]
  local ancho = vim.api.nvim_win_get_width(win) - vim.fn.getwininfo(win)[1].textoff - 2
  local g = sugerencias(buf, fila)
  if g and #g.lista > 0 then
    local n = #g.lista
    local c = g.actual or g.lista[1]
    local linea = require("config.ia_sugerencias").linea(g.buf, c)
    local una = linea and ("Ctrl+y → esta (línea %d)"):format(linea) or "Ctrl+y → esta"
    vim.api.nvim_buf_set_extmark(buf, ns_pista, c.ini - 1, 0, {
      virt_lines = { { { " " .. que_quepa(ancho, {
        ("Ctrl+Enter → ver las %d sugerencias en %s y decidir una por una · %s"):format(n, nombre_de(g.buf), una),
        ("Ctrl+Enter → las %d sugerencias en el texto · %s"):format(n, una),
        ("Ctrl+Enter → las %d en el texto"):format(n),
      }) .. " ", "DiagnosticVirtualTextHint" } } }, virt_lines_above = true,
    })
    return
  end
  local b, d, es_nota = para_nota(buf, fila, false)
  if not es_nota then
    b = elegir_bloque(buf, fila)
    d = b and destino(false, b)
  end
  if not b then
    return
  end
  local texto = b.cortado and not (d and d.automatico)
      and que_quepa(ancho, { "⚠ La respuesta se cortó: pide «repite el código completo»", "⚠ Código incompleto" })
      or d and que_quepa(ancho, {
        "Ctrl+y → " .. d.texto .. " (lo revisas antes) · gy copiar",
        "Ctrl+y → " .. d.texto .. " (lo revisas)",
        "Ctrl+y → " .. d.texto,
        "Ctrl+y → revisar en el archivo",
      })
      or que_quepa(ancho, { "Ctrl+y → abre antes un archivo · gy copiar", "gy copiar" })
  vim.api.nvim_buf_set_extmark(buf, ns_pista, #b.lineas > 0 and (not es_nota or b.explicito) and b.ini or b.ini - 1, 0, {
    virt_lines = { { { " " .. texto .. " ", "DiagnosticVirtualTextHint" } } }, virt_lines_above = true,
  })
end

local PIES = {
  " Ctrl+Enter enviar · Ctrl+y llevar el código al archivo y revisarlo · gP debajo del cursor · gy copiar · ? atajos ",
  " Ctrl+Enter enviar · Ctrl+y revisar el código en el archivo · gy copiar · ? más ",
  " Ctrl+Enter enviar · Ctrl+y código al archivo · ? más ",
  " Ctrl+y código al archivo · ? más ",
}

--- Registra todo. Se llama una vez desde el arranque (init de CodeCompanion).
function M.setup()
  local g = vim.api.nvim_create_augroup("ia_aplicar", { clear = true })

  -- Último archivo normal visitado: es adonde va el código
  local function recordar()
    local win = vim.api.nvim_get_current_win()
    if es_archivo(win) then
      origen = { win = win, buf = vim.api.nvim_win_get_buf(win) }
    end
  end
  vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter" }, { group = g, callback = recordar })
  recordar()

  vim.api.nvim_create_autocmd("FileType", {
    group = g, pattern = "codecompanion",
    callback = function(ev)
      vim.api.nvim_create_autocmd({ "CursorMoved", "BufEnter" }, {
        group = g, buffer = ev.buf, callback = function() pista(ev.buf) end,
      })
    end,
  })
  -- Al terminar la respuesta el cursor puede no moverse: se pone la pista de una vez
  vim.api.nvim_create_autocmd("User", {
    group = g, pattern = "CodeCompanionChatDone",
    callback = function(ev)
      local buf = ev.data and ev.data.bufnr
      if buf then
        vim.schedule(function() pista(buf) end)
      end
    end,
  })

  -- La caja «Editar con IA» (<leader>ae) solo manda texto: CodeCompanion no adjunta imágenes
  -- en la edición en línea. Sin esto, <leader>ii (img-clip) escribía una ruta que la IA no
  -- puede abrir. Mejor decir cómo hacerlo en el chat.
  vim.api.nvim_create_autocmd("FileType", {
    group = g, pattern = "codecompanion_input",
    callback = function(ev)
      vim.keymap.set("n", "<leader>ii", function()
        avisar("«Editar con IA» no admite imágenes.\nUsa el chat: selecciona el código, <leader>aq y luego <leader>ii.\n"
          .. "Cuando responda, Ctrl+y lleva el código al archivo para revisarlo.", vim.log.levels.WARN, { timeout = 8000 })
      end, { buffer = ev.buf, desc = "Imágenes: no se admiten aquí (usa el chat <leader>aq)" })
    end,
  })

  -- Pie con las teclas, en cada ventana flotante de chat. Se pone al abrir la ventana, al
  -- reconocer el tipo de archivo y al abrir el chat (según el orden, alguno llega tarde).
  local function poner_pie(buf)
    if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].filetype ~= "codecompanion" then
      return
    end
    for _, win in ipairs(vim.fn.win_findbuf(buf)) do
      if vim.api.nvim_win_get_config(win).relative ~= "" then
        local pie = que_quepa(vim.api.nvim_win_get_width(win) - 2, PIES)
        pcall(vim.api.nvim_win_set_config, win, { footer = pie, footer_pos = "center" })
      end
    end
  end
  vim.api.nvim_create_autocmd({ "BufWinEnter", "FileType" }, {
    group = g,
    callback = function(ev)
      poner_pie(ev.buf)
      vim.schedule(function() poner_pie(ev.buf) end)
    end,
  })
  vim.api.nvim_create_autocmd("User", {
    group = g, pattern = { "CodeCompanionChatOpened", "CodeCompanionChatCreated" },
    callback = function(ev)
      local buf = ev.data and ev.data.bufnr
      if buf then
        vim.schedule(function() poner_pie(buf) end)
      end
    end,
  })

  vim.keymap.set("n", "<leader>ay", function() M.pegar_ultimo(false) end,
    { desc = "📋 Traer aquí el último código del chat (lo revisas antes)" })
  vim.keymap.set("x", "<leader>ay", function() M.pegar_ultimo(true) end,
    { desc = "📋 Reemplazar lo seleccionado con el último código del chat (revisar parte por parte)" })
end

return M
