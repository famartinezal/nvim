-- Comentar archivos largos con IA, por partes (<leader>aC, :IAComentar).
--
-- En el chat, «comenta este archivo» obliga a la IA a reescribirlo entero: en uno largo la
-- respuesta se corta, cuesta más y puede cambiar código. Aquí se le envían partes de unas
-- 200 líneas numeradas y solo devuelve «línea| comentario». Neovim pone cada comentario en su
-- sitio, así que tu código no pasa por la IA de vuelta. Al final se revisa bloque por bloque
-- con las teclas de siempre (config/ia_revision.lua) y nada queda escrito sin aceptarlo.
--
--   :IAComentar      el archivo, o las líneas seleccionadas
--   :IAComentar!     cancela lo que esté en curso
-- La instrucción que recibe la IA está en prompts/comun.lua (comentar_partes).

local M = {}

M.por_parte = 200 -- líneas por petición
M.a_la_vez = 3 -- peticiones simultáneas
M.ancho = 80 -- columnas de un comentario, con su sangría: más largo, el linter de R avisa

local trabajo -- el único en curso, o el que espera a que lo revises

local function avisar(msg, nivel, extra)
  vim.notify(msg, nivel or vim.log.levels.INFO,
    vim.tbl_extend("force", { title = "IA: comentar", id = "ia_comentar" }, extra or {}))
end

----------------------------------------------------------------------------------------------
-- Dónde se puede poner un comentario
----------------------------------------------------------------------------------------------

local con_bloques = { quarto = true, rmd = true, markdown = true }
local signo = { r = "# %s", python = "# %s", julia = "# %s", bash = "# %s", sh = "# %s", sql = "-- %s",
  duckdb = "-- %s", lua = "-- %s", js = "// %s", ojs = "// %s", rust = "// %s", cpp = "// %s", rcpp = "// %s" }
local continua = { python = "\\", sh = "\\", bash = "\\", zsh = "\\", make = "\\", c = "\\", cpp = "\\",
  ps1 = "`", dosbatch = "^" }

--- Formato del comentario para cada línea (o nil si ahí no va ninguno), y en `baja`, las líneas
--- cuyo comentario debe ir más abajo (la apertura del bloque y sus opciones «#|»).
local function formatos(buf, lineas)
  local ft, res, baja = vim.bo[buf].filetype, {}, {}
  if not con_bloques[ft] then
    local cs = vim.bo[buf].commentstring
    if cs == "" or not cs:find("%%s") then
      return nil
    end
    local antes, despues = cs:match("^(.-)%s*%%s%s*(.-)$")
    local f = antes .. " %s" .. (despues ~= "" and (" " .. despues) or "")
    for i in ipairs(lineas) do res[i] = f end
    if lineas[1] and (lineas[1]:match("^#!") or lineas[1]:match("^<[?!]")) then
      res[1], baja[1] = nil, true
    end
    return res, baja
  end
  local cierre, f, opciones
  for i, l in ipairs(lineas) do
    if cierre then
      if l:match("^%s*(`+)%s*$") and #l:match("(`+)") >= cierre then
        cierre = nil
      elseif opciones and (l:match("^%s*#|") or l:match("^%s*%-%-|") or l:match("^%s*//|")) then
        baja[i] = f and true or nil
      else
        opciones, res[i] = false, f
      end
    else
      local marcas, lang = l:match("^%s*(```+)%s*{?%.?([%w_]+)")
      if marcas then
        cierre, f, opciones = #marcas, signo[lang:lower()], true
        baja[i] = f and true or nil
      end
    end
  end
  return res, baja
end

--- Líneas que están dentro de un texto o comentario de varias líneas → la línea donde empieza.
local function textos_largos(buf)
  local dentro = {}
  local function ver(nodo)
    local s, _, e, col = nodo:range()
    if e == s then
      return
    end
    local tipo = nodo:type()
    if tipo:find("string") or tipo:find("heredoc") or tipo:find("comment") or tipo:find("block_scalar")
      or tipo:find("dollar") or tipo:find("literal") then
      for i = s + 2, col == 0 and e or e + 1 do
        dentro[i] = math.min(dentro[i] or s + 1, s + 1)
      end
      return
    end
    for h in nodo:iter_children() do ver(h) end
  end
  pcall(function()
    local p = vim.treesitter.get_parser(buf)
    p:parse(true)
    p:for_each_tree(function(arbol) ver(arbol:root()) end)
  end)
  return dentro
end

--- Línea donde de verdad va un comentario pedido para la línea n: nunca dentro de un texto de
--- varias líneas ("""…""", $$…$$) ni en medio de una instrucción partida con «\».
local function sitio(buf, lineas, res, baja, dentro, n)
  while baja[n] do n = n + 1 end
  local corte = continua[vim.bo[buf].filetype]
  local movido = true
  while movido and n > 1 do
    movido = false
    if corte and vim.endswith(lineas[n - 1], corte) and not lineas[n - 1]:match("^%s*#") then
      n, movido = n - 1, true
    end
    if dentro[n] then
      n, movido = dentro[n], true
    end
  end
  return res[n] and lineas[n]:find("%S") and n or nil
end

--- Elementos del código sin comentarios: si cambian al insertar, algún comentario cayó mal.
local function elementos(texto, lang)
  local ok, p = pcall(vim.treesitter.get_string_parser, texto, lang)
  if not ok then
    return nil
  end
  local t = {}
  local function ver(nodo)
    if nodo:type():find("comment") then
      return
    end
    if nodo:child_count() == 0 then
      t[#t + 1] = nodo:type() .. "=" .. vim.treesitter.get_node_text(nodo, texto)
    end
    for h in nodo:iter_children() do ver(h) end
  end
  ver(p:parse()[1]:root())
  return table.concat(t, "\1")
end

----------------------------------------------------------------------------------------------
-- Partes y respuestas
----------------------------------------------------------------------------------------------

--- Corta s..e en partes, de preferencia en una línea vacía seguida de una sin sangría.
function M.partir(lineas, s, e)
  local partes = {}
  while s <= e do
    local fin = e
    if e - s + 1 > M.por_parte * 1.25 then
      fin = s + M.por_parte - 1
      local vacia
      for i = fin, s + math.floor(M.por_parte * 0.6), -1 do
        if not lineas[i]:find("%S") then
          if lineas[i + 1]:match("^%S") then
            vacia = i
            break
          end
          vacia = vacia or i
        end
      end
      fin = vacia or fin
    end
    partes[#partes + 1] = { s = s, e = fin }
    s = fin + 1
  end
  return partes
end

-- Lo más visible del archivo, para que los comentarios de una parte tengan en cuenta el resto
local function esquema(lineas)
  local t = {}
  for i, l in ipairs(lineas) do
    if l:match("^#+%s.+[%-=#]%s*$") or l:match("^[%w_.]+%s*<%-%s*function") or l:match("^def ") or l:match("^class ")
      or l:match("^library%(") or l:match("^import ") or l:match("^from %S+ import") or l:match("^local function")
      or l:match("^function") or l:match("^pub ") or l:match("^fn ") or l:upper():match("^CREATE ") or l:match("^## ") then
      t[#t + 1] = i .. "| " .. l:sub(1, 100)
      if #t == 60 then break end
    end
  end
  return table.concat(t, "\n")
end

local function pregunta(t, p)
  local cuerpo = {}
  for i = p.s, p.e do
    local l = t.lineas[i]
    -- Una línea enorme (datos pegados) se recorta: solo se necesita saber de qué trata
    cuerpo[#cuerpo + 1] = i .. "| " .. (#l > 400 and (vim.fn.strcharpart(l, 0, 300) .. " …") or l)
  end
  return table.concat({
    ("Archivo: %s (%s, %d líneas). Comenta solo las líneas %d a %d."):format(t.nombre, t.ft, #t.lineas, p.s, p.e),
    t.extra ~= "" and ("Indicaciones del usuario: " .. t.extra) or "",
    #t.partes > 1 and ("Esquema del archivo completo, solo como contexto:\n" .. t.esquema) or "",
    "Código:\n" .. table.concat(cuerpo, "\n"),
  }, "\n\n")
end

--- «12| texto» → { n, texto, titulo }. Se ignora lo que no tenga esa forma o caiga fuera de la parte.
function M.leer(texto, p)
  local res = {}
  for l in vim.gsplit(texto, "\n", { plain = true }) do
    local n, c = l:match("^%s*(%d+)%s*|%s*(.-)%s*$")
    n = tonumber(n)
    if n and c ~= "" and n >= p.s and n <= p.e then
      local titulo = c:match("^==+%s*(.-)%s*=*$")
      res[#res + 1] = { n = n, texto = titulo or c, titulo = titulo ~= nil }
    end
  end
  return res
end

--- Pide una parte a la API de Anthropic. al_terminar(texto, motivo, error, costo).
--- Está en M para poder reemplazarla al probar, sin gastar.
function M.pedir(sistema, usuario, al_terminar)
  require("lazy").load({ plugins = { "codecompanion.nvim" } })
  local adaptadores = require("codecompanion.adapters")
  local ad = vim.deepcopy(adaptadores.resolve("anthropic"))
  ad.opts.stream = false
  ad:map_schema_to_params(require("codecompanion.schema").get_default(ad, {}))
  local listo = false
  local function fin(...)
    if not listo then
      listo = true
      al_terminar(...)
    end
  end
  return require("codecompanion.http").new({ adapter = ad }):send({
    messages = ad:map_roles({ { role = "system", content = sistema }, { role = "user", content = usuario } }),
  }, {
    silent = true,
    on_done = function(data)
      -- parse_chat devuelve el texto y, de paso, anota el gasto (config/ia_gasto.lua)
      local r = adaptadores.call_handler(ad, "parse_chat", { data = data })
      local ok, j = pcall(vim.json.decode, data and data.body or "", { luanil = { object = true } })
      if not (ok and j.usage) then
        return fin(nil, nil, "respuesta que no se pudo leer")
      end
      fin(r and r.output and r.output.content or "", j.stop_reason, nil, require("config.ia_gasto").costo(j.model, j.usage))
    end,
    on_error = function(err)
      local cuerpo = type(err.stderr) == "table" and err.stderr.body or err.stderr or err.message
      local ok, j = pcall(vim.json.decode, cuerpo or "")
      fin(nil, nil, ok and type(j) == "table" and j.error and j.error.message or tostring(err.message or cuerpo))
    end,
  })
end

----------------------------------------------------------------------------------------------
-- Juntar y revisar
----------------------------------------------------------------------------------------------

--- Columnas que ocupa. No es strdisplaywidth(): esa suma la marca de línea partida de la ventana.
local function columnas(s)
  return vim.api.nvim_strwidth((s:gsub("\t", (" "):rep(vim.bo.tabstop))))
end

--- Reparte un texto en líneas de hasta `ancho` columnas, sin partir palabras.
local function ajustar(texto, ancho)
  local res, actual = {}, ""
  for palabra in texto:gmatch("%S+") do
    local junto = actual == "" and palabra or (actual .. " " .. palabra)
    if actual ~= "" and columnas(junto) > ancho then
      res[#res + 1], actual = actual, palabra
    else
      actual = junto
    end
  end
  if actual ~= "" then res[#res + 1] = actual end
  return res
end

--- Pone los comentarios sobre sus líneas. Devuelve las líneas nuevas y cuántos entraron.
function M.insertar(buf, comentarios)
  local lineas = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local res, baja = formatos(buf, lineas)
  local dentro = textos_largos(buf)
  local en, parrafo = {}, nil
  for _, c in ipairs(comentarios) do
    local n = c.n >= 1 and c.n <= #lineas and sitio(buf, lineas, res, baja, dentro, c.n)
    if n then
      local f, texto = res[n], c.texto
      local ini, cola = f:match("^(.-) %%s ?(.-)$")
      -- La IA a veces repite el signo de comentario
      while vim.startswith(texto, ini) do texto = vim.trim(texto:sub(#ini + 1)) end
      if cola ~= "" then texto = vim.trim((texto:gsub(vim.pesc(cola), ""))) end
      -- Los títulos con «----» salen en el esquema de Positron y RStudio
      if c.titulo then texto = texto .. " ----" end
      local sangria = lineas[n]:match("^%s*")
      local function linea(t) return sangria .. f:gsub("%%s", function() return t end) end
      local l = vim.trim(linea(texto))
      if texto ~= "" and l ~= vim.trim(lineas[n - 1] or "") and l ~= vim.trim(lineas[n]) then
        -- Las frases seguidas sobre una misma línea forman un párrafo; títulos y viñetas van aparte
        local suelto = c.titulo or texto:match("^[-*•] ") or texto:match("^%d+[.)] ")
        if parrafo and parrafo.n == n and parrafo.de == c.n and not suelto and not parrafo.titulo then
          parrafo.texto = parrafo.texto .. " " .. texto
        else
          parrafo = { n = n, de = c.n, texto = texto, titulo = c.titulo }
          en[#en + 1] = parrafo
        end
        local libre = math.max(40, M.ancho - columnas(linea("")))
        parrafo.lineas = vim.tbl_map(linea, c.titulo and { texto } or ajustar(parrafo.texto, libre))
      end
    end
  end
  local function armar(lista)
    local por_linea, nuevas = {}, {}
    for _, x in ipairs(lista) do
      por_linea[x.n] = por_linea[x.n] or {}
      vim.list_extend(por_linea[x.n], x.lineas)
    end
    for i, l in ipairs(lineas) do
      vim.list_extend(nuevas, por_linea[i] or {})
      nuevas[#nuevas + 1] = l
    end
    return nuevas
  end
  -- Comprobación final: el código, sin comentarios, debe ser exactamente el mismo
  local lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
  if lang and not con_bloques[vim.bo[buf].filetype] then
    local original = elementos(table.concat(lineas, "\n"), lang)
    local function sirven(lista)
      if #lista == 0 or elementos(table.concat(armar(lista), "\n"), lang) == original then
        return lista
      elseif #lista == 1 then
        return {}
      end
      local m = math.floor(#lista / 2)
      return vim.list_extend(sirven(vim.list_slice(lista, 1, m)), sirven(vim.list_slice(lista, m + 1)))
    end
    if original then en = sirven(en) end
  end
  return armar(en), #en
end

-- Si editaste el archivo mientras la IA respondía, cada comentario sigue a su línea; si esa
-- línea cambió, se descarta.
local function reubicar(viejas, nuevas, comentarios)
  if vim.deep_equal(viejas, nuevas) then
    return comentarios
  end
  local comparar = (vim.text and vim.text.diff) or vim.diff
  local cambios = comparar(table.concat(viejas, "\n") .. "\n", table.concat(nuevas, "\n") .. "\n", { result_type = "indices" })
  local res = {}
  for _, c in ipairs(comentarios) do
    local corre, vale = 0, true
    for _, h in ipairs(cambios) do
      if h[2] > 0 and c.n >= h[1] and c.n < h[1] + h[2] then
        vale = false
      elseif c.n > h[1] then
        corre = corre + h[4] - h[2]
      end
    end
    if vale then res[#res + 1] = vim.tbl_extend("force", c, { n = c.n + corre }) end
  end
  return res
end

local function revisar(t)
  trabajo = nil
  if not vim.api.nvim_buf_is_valid(t.buf) then
    return avisar("El archivo se cerró: no hay dónde poner los comentarios.", vim.log.levels.WARN)
  end
  local antes = vim.api.nvim_buf_get_lines(t.buf, 0, -1, false)
  local despues, n = M.insertar(t.buf, reubicar(t.lineas, antes, t.comentarios))
  if n == 0 then
    return avisar("La IA no propuso comentarios nuevos" .. (t.falta and (".\n" .. t.falta) or " para estas líneas."),
      t.falta and vim.log.levels.WARN or nil, { timeout = 10000 })
  end
  require("config.ia_revision").revisar({ buf = t.buf, antes = antes, despues = despues, origen = "la IA (comentarios)" })
  avisar(("%d comentarios para revisar%s%s"):format(n, t.costo and (" · costó " .. require("config.ia_gasto").usd(t.costo)) or "",
    t.falta and ("\n" .. t.falta) or ""), t.falta and vim.log.levels.WARN or nil, { timeout = 12000 })
end

local function terminar(t)
  t.listo = true
  table.sort(t.comentarios, function(a, b)
    if a.n ~= b.n then return a.n < b.n end
    return a.orden < b.orden
  end)
  if #t.faltan > 0 then
    table.sort(t.faltan, function(a, b) return a.s < b.s end)
    local r = vim.tbl_map(function(p) return p.s .. "–" .. p.e end, t.faltan)
    t.falta = "⚠ Sin comentar las líneas " .. table.concat(r, ", ") .. (t.error and (": " .. t.error) or "")
      .. "\nSelecciónalas y repite <leader>aC."
  end
  -- No te saca de lo que estés haciendo: si estás en otro archivo o escribiendo, espera
  if vim.api.nvim_get_current_buf() == t.buf and vim.fn.mode() == "n" then
    revisar(t)
  else
    avisar(("✓ Comentarios listos para %s.\nVe al archivo y pulsa <leader>aC para revisarlos."):format(t.nombre), nil, { timeout = false })
  end
end

local function seguir(t)
  while t.activas < M.a_la_vez and t.siguiente <= #t.partes do
    local p = t.partes[t.siguiente]
    t.siguiente, t.activas = t.siguiente + 1, t.activas + 1
    p.pedido = M.pedir(t.sistema, pregunta(t, p), vim.schedule_wrap(function(texto, motivo, err, costo)
      if t.cancelado then return end
      t.activas, t.hechas = t.activas - 1, t.hechas + 1
      if costo then t.costo = (t.costo or 0) + costo end
      if motivo == "max_tokens" and texto then
        texto = texto:gsub("[^\n]*$", "") -- la última línea puede estar a medias
      end
      local lista = texto and motivo ~= "refusal" and M.leer(texto, p) or {}
      for _, c in ipairs(lista) do
        c.orden = #t.comentarios + 1
        t.comentarios[c.orden] = c
      end
      if err or motivo == "refusal" then
        t.error = err or "la IA no quiso responder"
        t.faltan[#t.faltan + 1] = p
      elseif motivo == "max_tokens" then
        t.error = "la respuesta se cortó"
        t.faltan[#t.faltan + 1] = { s = #lista > 0 and math.min(lista[#lista].n + 1, p.e) or p.s, e = p.e }
      end
      if t.hechas == #t.partes then
        return terminar(t)
      end
      avisar(("Comentando %s: %d de %d partes…"):format(t.nombre, t.hechas, #t.partes), nil, { timeout = false })
      seguir(t)
    end))
  end
end

function M.cancelar()
  if not trabajo then
    return avisar("No hay nada en curso.")
  end
  trabajo.cancelado = true
  for _, p in ipairs(trabajo.partes) do
    if p.pedido and p.pedido.cancel then pcall(p.pedido.cancel) end
  end
  trabajo = nil
  avisar("Cancelado: el archivo quedó igual.")
end

--- Comenta las líneas s..e de este búfer (sin ellas, todo el archivo).
function M.comentar(s, e)
  local buf = vim.api.nvim_get_current_buf()
  if trabajo then
    if trabajo.listo and (trabajo.buf == buf or not vim.api.nvim_buf_is_valid(trabajo.buf)) then
      return revisar(trabajo)
    end
    return avisar(trabajo.listo and ("Primero revisa los comentarios de " .. trabajo.nombre .. " (<leader>aC en ese archivo).")
      or ("Ya estoy comentando " .. trabajo.nombre .. ". Para cancelar: :IAComentar!"), vim.log.levels.WARN)
  end
  local ia = require("config.ia")
  if not ia.listo() then
    return
  end
  local lineas = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local res = vim.bo[buf].buftype == "" and vim.bo[buf].modifiable and formatos(buf, lineas)
  if not res then
    return avisar("Este tipo de archivo no admite comentarios.", vim.log.levels.WARN)
  end
  s, e = s or 1, e or #lineas
  local partes = vim.tbl_filter(function(p)
    for i = p.s, p.e do
      if res[i] and lineas[i]:find("%S") then return true end
    end
    return false
  end, M.partir(lineas, s, e))
  if #partes == 0 then
    return avisar("No hay código que comentar en esas líneas.", vim.log.levels.WARN)
  end
  local function empezar(extra)
    if trabajo then
      return
    end
    local nombre = vim.fs.basename(vim.api.nvim_buf_get_name(buf))
    trabajo = {
      buf = buf, nombre = nombre ~= "" and nombre or "[sin nombre]", ft = vim.bo[buf].filetype, lineas = lineas,
      partes = partes, extra = vim.trim(extra), esquema = esquema(lineas), sistema = ia.comun().comentar_partes,
      comentarios = {}, faltan = {}, siguiente = 1, activas = 0, hechas = 0,
    }
    avisar(("Comentando %s: 0 de %d partes…\nPuedes seguir trabajando. Cancelar: :IAComentar!"):format(trabajo.nombre, #partes),
      nil, { timeout = false })
    seguir(trabajo)
  end
  vim.ui.select(M.estilos, {
    prompt = ("Comentar %s (%d líneas, %d parte%s, %s)"):format(e - s + 1 == #lineas and "el archivo" or "la selección",
      e - s + 1, #partes, #partes == 1 and "" or "s", (ia.modelo:gsub("^claude%-", ""))),
    format_item = function(x) return x.nombre end,
  }, function(x)
    if not x then
      return
    elseif x.pide then
      vim.ui.input({ prompt = "¿Qué deben tener en cuenta los comentarios? " }, function(texto)
        if texto and texto:find("%S") then empezar(texto) end
      end)
    else
      empezar(x.pedido)
    end
  end)
end

-- Lo que ofrece el menú. Todos siguen las mismas reglas (prompts/comun.lua): rigor y lenguaje sencillo.
M.estilos = {
  { nombre = "✅ Breves y claros: qué hace cada paso y por qué (recomendado)", pedido = "" },
  { nombre = "🎓 Para aprender: además explica el concepto o método la primera vez",
    pedido = "El lector está aprendiendo. La primera vez que aparezca un método, un índice o una función importante,"
      .. " agrega una o dos líneas: qué es, para qué sirve aquí y cómo se interpreta su resultado, con un ejemplo corto"
      .. " si ayuda. No repitas la explicación después." },
  { nombre = "✏️ Con una indicación mía…", pide = true },
}

function M.comandos()
  vim.api.nvim_create_user_command("IAComentar", function(o)
    if o.bang then
      return M.cancelar()
    end
    M.comentar(o.range > 0 and o.line1 or nil, o.range > 0 and o.line2 or nil)
  end, { range = true, bang = true, desc = "IA: comentar el archivo o la selección por partes (! cancela)" })
end

return M
