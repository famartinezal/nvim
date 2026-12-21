-- Gasto de la IA (API de Anthropic): cuánto llevas y cuánto te queda.
--
-- Lo gastado se calcula con el consumo exacto que Anthropic informa en cada respuesta
-- (entrada, caché leída, caché escrita y salida) y los precios públicos de la tabla de abajo.
-- Lo que queda es una estimación: la API no informa el saldo. Lo anotas con :IASaldo 87.40
-- (copiado de la consola) y aquí se le resta lo que gastes desde entonces en Neovim.
-- Lo que gastes con la misma clave fuera de Neovim no se ve: vuelve a anotar el saldo de vez en cuando.
--
-- Se guarda en %LOCALAPPDATA%\nvim-data\codecompanion\gasto.json (sin datos de los chats).

local M = {}

M.consola = "https://platform.claude.com/spending/billing"
M.archivo = vim.fs.joinpath(vim.fn.stdpath("data"), "codecompanion", "gasto.json")

-- US$ por millón de tokens: entrada, escritura en caché de 5 min y de 1 h, lectura de caché, salida.
-- Fuente: https://platform.claude.com/docs/en/about-claude/pricing (consultada el 2026-12-18).
local precios = {
  ["claude-fable-5-2"] = { 8, 10, 16, 0.20, 40 },
  ["claude-opus-5-6"] = { 4, 5, 8, 0.20, 20 }, -- los 5.6 se agregaron el 2026-12-21
  ["claude-sonnet-5-6"] = { 2, 2.50, 4, 0.10, 10 },
  ["claude-opus-5-5"] = { 4, 5, 8, 0.20, 20 },
  ["claude-sonnet-5-5"] = { 2, 2.50, 4, 0.10, 10 },
  ["claude-haiku-5-5"] = { 0.10, 0.125, 0.20, 0.01, 0.50 },
  ["claude-fable-5-1"] = { 10, 12.50, 20, 0.25, 50 },
  ["claude-fable-5"] = { 10, 12.50, 20, 1, 50 },
  ["claude-opus-5"] = { 5, 6.25, 10, 0.50, 25 },
  ["claude-opus-4-8"] = { 5, 6.25, 10, 0.50, 25 },
  ["claude-opus-4-7"] = { 5, 6.25, 10, 0.50, 25 },
  ["claude-opus-4-6"] = { 5, 6.25, 10, 0.50, 25 },
  ["claude-sonnet-5"] = { 2, 2.50, 4, 0.20, 10 },
  ["claude-sonnet-4-6"] = { 3, 3.75, 6, 0.30, 15 },
  ["claude-haiku-4-5"] = { 1, 1.25, 2, 0.10, 5 },
}
-- Haiku 5.5 cobra más cuando la petición pasa de 100 000 tokens de entrada (contando la caché)
local haiku_largo = { 0.50, 0.625, 1, 0.05, 2.50 }
local busqueda_web = 0.01 -- US$ por búsqueda web (10 US$ por 1 000)

local meses = { "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto",
  "septiembre", "octubre", "noviembre", "diciembre" }

-- En memoria: lo de esta sesión de Neovim y lo de la última petición de cada chat (por adaptador)
local sesion = { usd = 0, peticiones = 0 }
local por_adaptador = setmetatable({}, { __mode = "k" })
local ultimo -- última petición registrada, por si el chat usa otra copia del adaptador
local avisado_saldo_bajo = false

----------------------------------------------------------------------------------------------
-- Formato y archivo
----------------------------------------------------------------------------------------------

--- 0.0031 → «US$0,003»; 12.5 → «US$12,50». Con coma decimal, como se escribe en Colombia.
function M.usd(v)
  if v == nil then
    return "US$?"
  end
  local s = (math.abs(v) < 1 and v ~= 0) and ("%.3f"):format(v) or ("%.2f"):format(v)
  return "US$" .. s:gsub("%.", ",")
end

local function mes_actual()
  return os.date("%Y-%m")
end

local function nombre_mes(clave)
  local a, m = clave:match("^(%d+)-(%d+)$")
  return a and (meses[tonumber(m)] .. " de " .. a) or clave
end

function M.leer()
  local f = io.open(M.archivo, "r")
  if not f then
    return { meses = {} }
  end
  local texto = f:read("*a")
  f:close()
  local ok, datos = pcall(vim.json.decode, texto, { luanil = { object = true, array = true } })
  if not ok or type(datos) ~= "table" then
    return { meses = {} }
  end
  datos.meses = datos.meses or {}
  return datos
end

local function escribir(datos)
  vim.fn.mkdir(vim.fs.dirname(M.archivo), "p")
  local f = io.open(M.archivo, "w")
  if f then
    f:write(vim.json.encode(datos))
    f:close()
  end
end

----------------------------------------------------------------------------------------------
-- Costo de una petición
----------------------------------------------------------------------------------------------

local function precio_de(modelo)
  if not modelo then
    return nil
  end
  if precios[modelo] then
    return precios[modelo]
  end
  -- Un id con fecha o sufijo (p. ej. claude-sonnet-5-5-20261001): el prefijo más largo que coincida
  local mejor, largo = nil, 0
  for id, p in pairs(precios) do
    if modelo:sub(1, #id) == id and #id > largo then
      mejor, largo = p, #id
    end
  end
  return mejor
end

--- Costo en US$ de un bloque `usage` de Anthropic, o nil si el modelo no está en la tabla.
function M.costo(modelo, u)
  local p = precio_de(modelo)
  if not p then
    return nil
  end
  local entrada = u.input_tokens or 0
  local lectura = u.cache_read_input_tokens or 0
  local escritura = u.cache_creation_input_tokens or 0
  -- Si la respuesta separa la caché de 5 min y la de 1 h, se usa; si no, se toma como de 5 min
  local cc = type(u.cache_creation) == "table" and u.cache_creation or {}
  local e1h = cc.ephemeral_1h_input_tokens or 0
  local e5m = cc.ephemeral_5m_input_tokens or (escritura - e1h)
  if p == precios["claude-haiku-5-5"] and entrada + lectura + escritura > 100000 then
    p = haiku_largo
  end
  local web = type(u.server_tool_use) == "table" and (u.server_tool_use.web_search_requests or 0) or 0
  return (entrada * p[1] + e5m * p[2] + e1h * p[3] + lectura * p[4] + (u.output_tokens or 0) * p[5]) / 1e6
    + web * busqueda_web
end

----------------------------------------------------------------------------------------------
-- Registro
----------------------------------------------------------------------------------------------

local function avisar_si_queda_poco(datos)
  local s = datos.saldo
  if avisado_saldo_bajo or not s then
    return
  end
  local queda = s.usd - (s.gastado_desde or 0)
  if queda < math.max(5, s.usd * 0.1) then
    avisado_saldo_bajo = true
    vim.notify(("Te quedan ≈%s de crédito de API. Revisa el saldo real en %s y anótalo con :IASaldo.")
      :format(M.usd(queda), M.consola), vim.log.levels.WARN, { title = "IA: saldo bajo" })
  end
end

--- Suma una petición terminada al mes, a la sesión y al saldo anotado.
function M.registrar(adaptador, modelo, u)
  local usd = M.costo(modelo, u)
  local r = {
    usd = usd,
    modelo = modelo,
    entrada = u.input_tokens or 0,
    lectura = u.cache_read_input_tokens or 0,
    escritura = u.cache_creation_input_tokens or 0,
    salida = u.output_tokens or 0,
  }
  ultimo = r
  local chat = por_adaptador[adaptador] or { usd = 0 }
  chat.ultimo, chat.usd = r, chat.usd + (usd or 0)
  por_adaptador[adaptador] = chat
  sesion.usd, sesion.peticiones = sesion.usd + (usd or 0), sesion.peticiones + 1

  -- Leer, sumar y escribir enseguida: así no se pisan dos Neovim abiertos a la vez
  local datos = M.leer()
  local clave = mes_actual()
  local m = datos.meses[clave] or { usd = 0, peticiones = 0, entrada = 0, lectura = 0, escritura = 0, salida = 0 }
  m.usd = m.usd + (usd or 0)
  m.peticiones = m.peticiones + 1
  for _, k in ipairs({ "entrada", "lectura", "escritura", "salida" }) do
    m[k] = (m[k] or 0) + r[k]
  end
  m.modelos = m.modelos or {}
  local nombre = modelo or "desconocido"
  m.modelos[nombre] = (m.modelos[nombre] or 0) + (usd or 0)
  if not usd then
    m.sin_precio = (m.sin_precio or 0) + 1
  end
  datos.meses[clave] = m
  if datos.saldo then
    datos.saldo.gastado_desde = (datos.saldo.gastado_desde or 0) + (usd or 0)
  end
  escribir(datos)
  avisar_si_queda_poco(datos)
end

--- Envuelve el adaptador de Anthropic para leer el consumo de cada respuesta sin cambiar nada
--- de lo que hace. Sirve para el chat y para «Editar con IA» (los dos pasan por chat_output).
function M.vigilar(adaptador)
  local h = adaptador and adaptador.handlers
  if type(h) ~= "table" or type(h.chat_output) ~= "function" or h._ia_gasto then
    return adaptador
  end
  h._ia_gasto = true
  -- Petición en curso, por copia del adaptador: lo de message_start espera a message_delta
  local en_curso = setmetatable({}, { __mode = "k" })

  local function cerrar(self)
    local p = en_curso[self]
    if p then
      en_curso[self] = nil
      pcall(M.registrar, self, p.modelo, p.usage)
    end
  end

  local function leer_consumo(self, data)
    local texto
    if type(data) == "table" then
      texto = data.body
    elseif type(data) == "string" and data:sub(1, 6) ~= "event:" then
      local i = data:find("{", 1, true)
      texto = i and data:sub(i)
    end
    if type(texto) ~= "string" or not texto:find("usage", 1, true) then
      return
    end
    local ok, json = pcall(vim.json.decode, texto, { luanil = { object = true, array = true } })
    if not ok or type(json) ~= "table" then
      return
    end
    if json.type == "message_start" and json.message and json.message.usage then
      cerrar(self) -- una petición anterior que no terminó (p. ej. detenida con Ctrl+c)
      en_curso[self] = { modelo = json.message.model, usage = vim.deepcopy(json.message.usage) }
    elseif json.type == "message_delta" and json.usage and en_curso[self] then
      -- message_delta trae los totales acumulados; manda sobre lo de message_start
      en_curso[self].usage = vim.tbl_extend("force", en_curso[self].usage, json.usage)
      cerrar(self)
    elseif json.type == "message" and json.usage then -- respuesta sin streaming
      pcall(M.registrar, self, json.model, json.usage)
    end
  end

  local chat_output = h.chat_output
  h.chat_output = function(self, data, tools)
    pcall(leer_consumo, self, data)
    return chat_output(self, data, tools)
  end
  -- Si la respuesta se corta antes de message_delta, igual se cobra lo que alcanzó a pasar
  local on_exit = h.on_exit
  h.on_exit = function(self, ...)
    cerrar(self)
    if on_exit then
      return on_exit(self, ...)
    end
  end
  return adaptador
end

----------------------------------------------------------------------------------------------
-- Lo que se muestra
----------------------------------------------------------------------------------------------

--- Lo que queda del saldo anotado, o nil si no se ha anotado.
function M.restante(datos)
  datos = datos or M.leer()
  local s = datos.saldo
  return s and (s.usd - (s.gastado_desde or 0)) or nil
end

--- Texto junto a «## Yo» al final de cada respuesta: tokens, costo, mes y saldo.
--- Ej.: « (1313 tokens · US$0,004 · mes US$1,23 · quedan ≈US$98,77)»
function M.texto_tokens(tokens, adaptador)
  local partes = { tokens .. " tokens" }
  local chat = por_adaptador[adaptador]
  local r = (chat and chat.ultimo) or ultimo
  if r and r.usd then
    partes[#partes + 1] = M.usd(r.usd)
  end
  local ok, datos = pcall(M.leer)
  if ok then
    local m = datos.meses[mes_actual()]
    if m then
      partes[#partes + 1] = "mes " .. M.usd(m.usd)
    end
    local queda = M.restante(datos)
    if queda then
      partes[#partes + 1] = "quedan ≈" .. M.usd(queda)
    end
  end
  return " (" .. table.concat(partes, " · ") .. ")"
end

--- Una línea para :IAEstado.
function M.resumen()
  local datos = M.leer()
  local m = datos.meses[mes_actual()]
  local queda = M.restante(datos)
  return ("Gasto este mes: %s · saldo: %s (`:IASaldo` para el detalle)"):format(
    M.usd(m and m.usd or 0), queda and ("≈" .. M.usd(queda)) or "sin anotar")
end

local function fmt_tokens(n)
  local s = tostring(math.floor(n or 0))
  return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

--- Ventana con el detalle: mes, sesión, saldo, por modelo y tokens.
function M.detalle()
  local datos = M.leer()
  local clave = mes_actual()
  local m = datos.meses[clave] or { usd = 0, peticiones = 0 }
  local l = { "# Gasto de la IA (API de Anthropic)", "" }
  l[#l + 1] = ("- **Este mes** (%s): %s en %d peticiones"):format(nombre_mes(clave), M.usd(m.usd), m.peticiones or 0)
  l[#l + 1] = ("- **Esta sesión** de Neovim: %s en %d peticiones"):format(M.usd(sesion.usd), sesion.peticiones)
  local s = datos.saldo
  if s then
    l[#l + 1] = ("- **Te quedan ≈%s**: anotaste %s el %s y desde entonces has gastado %s en Neovim")
      :format(M.usd(M.restante(datos)), M.usd(s.usd), s.fecha or "?", M.usd(s.gastado_desde or 0))
    local a, mm, d = (s.fecha or ""):match("^(%d+)-(%d+)-(%d+)")
    if a then
      local desde = os.time({ year = tonumber(a), month = tonumber(mm), day = tonumber(d), hour = 0 })
      local dias = math.floor((os.time() - desde) / 86400)
      if dias >= 7 then
        l[#l + 1] = ("  ⚠️ El saldo se anotó hace %d días: vuelve a anotarlo para que la cuenta no se desvíe."):format(dias)
      end
    end
  else
    l[#l + 1] = "- **Saldo:** sin anotar. Cópialo de la consola y escribe, por ejemplo, `:IASaldo 87.40`"
  end
  if m.modelos and next(m.modelos) then
    l[#l + 1] = ""
    l[#l + 1] = "## Por modelo, este mes"
    l[#l + 1] = "| Modelo | Gasto |"
    l[#l + 1] = "|---|---:|"
    local ids = vim.tbl_keys(m.modelos)
    table.sort(ids, function(x, y) return m.modelos[x] > m.modelos[y] end)
    for _, id in ipairs(ids) do
      l[#l + 1] = ("| `%s` | %s |"):format(id, M.usd(m.modelos[id]))
    end
  end
  if (m.peticiones or 0) > 0 then
    l[#l + 1] = ""
    l[#l + 1] = "## Tokens este mes"
    l[#l + 1] = ("Entrada %s · caché leída %s · caché escrita %s · salida %s"):format(
      fmt_tokens(m.entrada), fmt_tokens(m.lectura), fmt_tokens(m.escritura), fmt_tokens(m.salida))
    if (m.sin_precio or 0) > 0 then
      l[#l + 1] = ("⚠️ %d peticiones con un modelo sin precio en la tabla: no se sumaron al gasto."):format(m.sin_precio)
    end
  end
  vim.list_extend(l, {
    "",
    "## De dónde salen estas cifras",
    "- **Gastado:** consumo exacto que Anthropic informa en cada respuesta × precios públicos del 2026-12-18.",
    "  Solo cuenta lo que pasa por Neovim; lo que gastes con la misma clave en otro lado no aparece.",
    "- **Lo que queda:** la API no informa el saldo. Es lo que anotaste menos lo gastado aquí desde entonces.",
    "- Saldo real y créditos del plan (vencen al final de cada ciclo, sin acumularse): " .. M.consola,
    "",
    "`:IASaldo 87.40` anota el saldo · `:IASaldo` abre esta ventana · `gx` sobre el enlace abre la consola",
  })
  require("config.ia").flotante("IA: gasto y saldo", l)
end

--- :IASaldo [monto]. Sin monto muestra el detalle; con monto (acepta 87.40 o 87,40) lo anota.
function M.comando(opts)
  local arg = vim.trim(opts.args or "")
  if arg == "" then
    return M.detalle()
  end
  local monto = tonumber((arg:gsub("[Uu][Ss]%$", ""):gsub("%$", ""):gsub(",", ".")))
  if not monto or monto < 0 then
    return vim.notify("Escribe el saldo en dólares, por ejemplo :IASaldo 87.40", vim.log.levels.ERROR, { title = "IA" })
  end
  local datos = M.leer()
  datos.saldo = { usd = monto, fecha = os.date("%Y-%m-%d %H:%M"), gastado_desde = 0 }
  escribir(datos)
  avisado_saldo_bajo = false
  vim.notify("Saldo anotado: " .. M.usd(monto) .. ". Desde ahora se le resta lo que gastes en Neovim.",
    vim.log.levels.INFO, { title = "IA" })
end

function M.comandos()
  vim.api.nvim_create_user_command("IASaldo", M.comando, {
    nargs = "?",
    desc = "Gasto y saldo de la IA; con un monto (p. ej. 87.40) anota el saldo de la consola",
  })
end

return M
