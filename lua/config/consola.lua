-- Enviar código desde Neovim a una consola de R, Python, Julia o psql en otro panel de
-- Herdr. Cada lenguaje tiene su propia consola, que se abre sola la primera vez.
local codigo = require("config.codigo")
local h = require("config.herdr")
local rutas = require("config.rutas")
local entornos = require("config.entornos")
local herdr = h.herdr

local M = {}

local scripts = rutas.config .. "/scripts"
-- Carpeta fija: la consola puede seguir abierta después de cerrar Neovim
local carpeta = vim.fs.normalize(vim.fn.stdpath("cache") .. "/consola")
local contador = 0
-- Cada orden a Herdr tarda ~0,3 s (0,07 s en arrancar herdr.exe y ~0,2 s en responder
-- el servidor, medido el 2026-12-12). Antes la lista de paneles caducaba a los 1,5 s y
-- casi cada Ctrl+Enter la pedía de nuevo esperando la respuesta: Neovim se congelaba
-- más de 1 s por línea. Ahora la lista se guarda y se renueva en segundo plano; si una
-- consola ya no existe, el envío falla con pane_not_found y se reintenta con la lista nueva.
local vigencia_paneles = 15000
local cache_paneles = { vence = 0, pane = nil, paneles = nil, vecinas = {} }
-- Consolas abiertas por este Neovim: valen aunque Herdr todavía no muestre su nombre
local abiertas = {}
local colas_envio = {}

local function avisar(texto, nivel)
  vim.notify(texto, nivel or vim.log.levels.WARN, { title = "Consola", id = "consola" })
end

local function info(texto)
  avisar(texto, vim.log.levels.INFO)
end

local function invalidar_paneles()
  cache_paneles = { vence = 0, pane = nil, paneles = nil, vecinas = {} }
end

-- Guarda la lista de paneles que devolvió Herdr. "pedida" es cuándo se pidió: una
-- consola abierta después todavía no puede aparecer en ella.
local function guardar_lista(r, pedida)
  local id_actual = vim.env.HERDR_PANE_ID
  local por_id = {}
  for _, p in ipairs(r and r.panes or {}) do
    por_id[p.pane_id] = p
  end
  local yo = por_id[id_actual]
  local encontrados = {}
  for _, p in pairs(por_id) do
    if yo and p.tab_id == yo.tab_id and p.label then
      encontrados[p.label] = p.pane_id
    end
  end
  for nombre, a in pairs(abiertas) do
    if por_id[a.panel] then
      encontrados[nombre] = encontrados[nombre] or a.panel
    elseif pedida > a.desde then
      abiertas[nombre] = nil -- la cerraron
    else
      encontrados[nombre] = a.panel
    end
  end
  local vecinas = {}
  for lang, id in pairs(cache_paneles.vecinas or {}) do
    if por_id[id] then
      vecinas[lang] = id
    end
  end
  cache_paneles = {
    pane = id_actual,
    vence = vim.uv.now() + vigencia_paneles,
    paneles = encontrados,
    por_id = por_id,
    vecinas = vecinas,
  }
  return encontrados
end

-- Pide la lista de paneles sin esperar la respuesta
local refrescando = false
local function refrescar_paneles()
  if refrescando or not h.dentro() then
    return
  end
  refrescando = true
  local pedida = vim.uv.now()
  h.herdr_async(function(ok, r)
    refrescando = false
    if ok and r then
      guardar_lista(r, pedida)
    end
  end, "pane", "list", "--workspace", vim.env.HERDR_PANE_ID:match("^[^:]+"))
end

-- Consolas recién abiertas que todavía no esperan órdenes (se define más abajo)
local cuando_lista

-- Serializa los envíos de cada panel y mantiene libre el hilo de UI.
-- "reintentar" se llama si el panel ya no existe (se cerró la consola).
local function enviar_async(panel, orden, reintentar)
  local cola = colas_envio[panel]
  if not cola then
    cola = { pendientes = {}, activa = false }
    colas_envio[panel] = cola
  end
  cola.pendientes[#cola.pendientes + 1] = { orden = orden, reintentar = reintentar }
  if cola.activa then
    return
  end
  local function siguiente()
    local proxima = table.remove(cola.pendientes, 1)
    if not proxima then
      cola.activa = false
      colas_envio[panel] = nil
      return
    end
    cola.activa = true
    -- Si la consola se acaba de abrir, el código espera a que esté lista
    cuando_lista(panel, function(lista)
      if not lista then
        cola.pendientes = {}
        cola.activa = false
        colas_envio[panel] = nil
        return
      end
      h.herdr_async(function(ok, _, err)
        if not ok then
          local perdidas = { proxima }
          vim.list_extend(perdidas, cola.pendientes)
          cola.pendientes = {}
          cola.activa = false
          colas_envio[panel] = nil
          invalidar_paneles()
          if tostring(err):find("pane_not_found", 1, true) and proxima.reintentar then
            -- La consola se cerró: se busca o se abre otra y se reenvía lo que faltaba
            for _, p in ipairs(perdidas) do
              if p.reintentar then
                p.reintentar()
              end
            end
            return
          end
          avisar("Herdr no pudo enviar el código: " .. tostring(err), vim.log.levels.ERROR)
          return
        end
        siguiente()
      end, "pane", "run", panel, proxima.orden)
    end)
  end
  siguiente()
end

-- Radian queda instalado con uv para no resolverlo al abrir cada consola. Si no está
-- instalado, se conserva uvx como alternativa. Para usar R.exe: vim.g.consola_r = "R".
local radian = "radian==0.8.0"
local python_radian = rutas.es_windows
    and vim.fs.normalize(vim.fn.stdpath("data") .. "/tools/radian/Scripts/python.exe")

local function usar_radian(e)
  return vim.g.consola_r ~= "R"
    and not (e and e.gestor == "Pixi")
    and python_radian
    and vim.uv.fs_stat(python_radian) ~= nil
end

local function powershell(texto)
  return "'" .. texto:gsub("'", "''") .. "'"
end

-- "entrada": cómo termina la pantalla cuando la consola espera una orden
local consolas = {
  r = {
    nombre = "Consola R",
    entrada = { "^>%s*$", "^r%$>%s*$" },
    orden = function(e)
      local exe = rutas.es_windows and "R.exe" or "R"
      local r = e and (e.r .. "/" .. exe) or exe
      local r_binario = vim.fn.exepath(r) ~= "" and vim.fs.normalize(vim.fn.exepath(r)) or r
      if usar_radian(e) then
        return ("& %s %s"):format(powershell(scripts .. "/consola_r.ps1"), powershell(r_binario))
      end
      if vim.g.consola_r ~= "R" and not (e and e.gestor == "Pixi") and vim.fn.executable("uvx") == 1 then
        return ("& 'uvx' '--quiet' '--python' '3.12' '%s' '--r-binary' '%s' '--quiet' '--profile' '%s/radian_perfil.R'"):format(
          radian,
          r_binario,
          scripts
        )
      end
      return (e and ("& '%s'"):format(r) or exe) .. " --no-save --quiet"
    end,
    variables = { R_PROFILE = scripts .. "/consola.R" },
  },
  python = {
    nombre = "Consola Python",
    entrada = { "^>>>%s*$", "^In %[%d+%]:%s*$" },
    orden = function(e)
      local py = e.python
      local args = "-q -i"
      if rutas.tiene_modulo(py, "IPython") then
        -- Los gráficos se abren en una ventana, sin bloquear la consola
        local grafico = rutas.tiene_modulo(py, "matplotlib") and " --matplotlib=tk" or ""
        args = "-m IPython --no-banner --no-confirm-exit" .. grafico .. " -i"
      end
      return ("& '%s' %s '%s/consola.py'"):format(py, args, scripts)
    end,
  },
  julia = {
    nombre = "Consola Julia",
    entrada = { "^julia>%s*$" },
    orden = function()
      return "julia --banner=no"
    end,
  },
  sql = { nombre = "Consola SQL", entrada = { "[=%-][>#]%s*$" } },
}

-- ¿El texto visible de una consola termina en su prompt (espera una orden)?
local function en_prompt(texto, lang)
  local ultima = ""
  for l in (texto or ""):gmatch("[^\r\n]+") do
    if l:find("%S") then
      ultima = l
    end
  end
  for _, patron in ipairs(consolas[lang].entrada) do
    if ultima:match(patron) then
      return true
    end
  end
  return false
end

local function esperando(panel, lang)
  return en_prompt(h.leer(panel), lang)
end

-- Una consola tarda en arrancar: PowerShell carga el perfil y luego R o IPython, y con
-- el equipo ocupado pasaba de 40 s. Antes Neovim se congelaba esperando y, al pasar
-- ese plazo, descartaba el código. Ahora se vigila en segundo plano y lo que se envíe
-- mientras tanto queda en cola hasta que aparezca el prompt.
local por_preparar = {}
local plazo_arranque = 120000

cuando_lista = function(panel, seguir)
  local p = por_preparar[panel]
  if not p then
    return seguir(true)
  end
  table.insert(p.esperan, seguir)
end

local function vigilar(panel)
  local p = por_preparar[panel]
  local function terminar(lista)
    por_preparar[panel] = nil
    if lista then
      if p.despues then
        p.despues()
      end
    else
      avisar(p.nombre .. " no respondió en 2 minutos. Mira el mensaje en su panel", vim.log.levels.ERROR)
    end
    for _, seguir in ipairs(p.esperan) do
      seguir(lista)
    end
  end
  local function revisar()
    local ok = pcall(vim.system, { vim.env.HERDR_BIN_PATH or "herdr", "pane", "read", panel, "--source", "visible" },
      { text = true }, function(r)
        vim.schedule(function()
          if r.code == 0 and en_prompt(r.stdout, p.lang) then
            return terminar(true)
          end
          if vim.uv.now() > p.vence then
            return terminar(false)
          end
          vim.defer_fn(revisar, 400)
        end)
      end)
    if not ok then
      terminar(false)
    end
  end
  revisar()
end

-- Cada entorno tiene su propia consola: "Consola Python · uv documentos"
local function titulo(lang, e)
  return consolas[lang].nombre .. (e and (" · " .. entornos.titulo(e)) or "")
end

-- Paneles de esta pestaña de Herdr, por nombre
-- La lista ya trae la pestaña, el nombre y el agente de cada panel, así que no se pide
-- aparte el panel propio ni los vecinos. Solo se espera a Herdr la primera vez (y al
-- abrir un archivo de código ya se pide en segundo plano); después se usa la guardada.
local function paneles_por_nombre()
  local id_actual = vim.env.HERDR_PANE_ID
  if cache_paneles.pane == id_actual and cache_paneles.paneles then
    if cache_paneles.vence <= vim.uv.now() then
      refrescar_paneles()
    end
    return cache_paneles.paneles
  end
  local pedida = vim.uv.now()
  return guardar_lista(herdr("pane", "list", "--workspace", id_actual:match("^[^:]+")), pedida)
end

-- Consola abierta a mano: un panel vecino, sin agente, que espere una orden de ese
-- lenguaje. Se busca una vez (dos o cuatro órdenes a Herdr) y se recuerda.
local function vecina(lang)
  paneles_por_nombre()
  local conocida = cache_paneles.vecinas[lang]
  if conocida then
    return conocida
  end
  local por_id = cache_paneles.por_id or {}
  for _, lado in ipairs({ "right", "down" }) do
    local r = herdr("pane", "neighbor", "--pane", vim.env.HERDR_PANE_ID, "--direction", lado)
    local id = r and r.neighbor and r.neighbor.neighbor_pane_id
    local p = id and por_id[id]
    local propia = p and (p.label or ""):match("^Consola ")
    if p and not p.agent and not propia and esperando(id, lang) then
      cache_paneles.vecinas[lang] = id
      return id
    end
  end
end

local function abrir(lang, paneles, e)
  local c = consolas[lang]
  if not c or not c.orden then
    avisar("Abre primero psql en el panel de la derecha o en el de abajo")
    return nil
  end
  local buf = vim.api.nvim_get_current_buf()
  local inicio, trabajo = rutas.carpetas_de(buf)

  -- La primera consola va a la derecha; las demás, debajo de la que ya esté
  local desde, direccion = vim.env.HERDR_PANE_ID, "right"
  for nombre, id in pairs(paneles) do
    if nombre:match("^Consola ") then
      desde, direccion = id, "down"
    end
  end

  local args = { "pane", "split", "--pane", desde, "--direction", direccion, "--cwd", inicio, "--no-focus" }
  local entorno = { NV_CONSOLA = carpeta, NV_CARPETA = trabajo }
  if e and e.gestor ~= "Colab" then
    entorno = vim.tbl_extend("force", entorno, (entornos.variables(buf, { lang })))
  end
  entorno = vim.tbl_extend("force", entorno, c.variables or {})
  local limpiar = vim.tbl_filter(function(v)
    return entorno[v] == nil
  end, entornos.sobran)
  if lang == "r" and usar_radian(e) then
    entorno.NV_CONSOLA_CLEAR_ENV = table.concat(limpiar, ",")
    entorno.NV_CONSOLA_PYTHON = python_radian
  end
  for k, v in pairs(entorno) do
    vim.list_extend(args, { "--env", k .. "=" .. v })
  end
  local r = herdr(unpack(args))
  if not (r and r.pane) then
    avisar("Herdr no pudo abrir el panel", vim.log.levels.ERROR)
    return nil
  end
  local panel = r.pane.pane_id
  local nombre = titulo(lang, e)
  -- Nombrar el panel y lanzar la consola no necesitan esperar (cada llamada a Herdr tarda ~0,4 s)
  local function sin_esperar(...)
    h.herdr_async(function() end, ...)
  end
  sin_esperar("pane", "rename", panel, nombre)
  paneles[nombre] = panel
  abiertas[nombre] = { panel = panel, desde = vim.uv.now() }
  cache_paneles = {
    pane = vim.env.HERDR_PANE_ID,
    vence = vim.uv.now() + vigencia_paneles,
    paneles = paneles,
    por_id = cache_paneles.por_id,
    vecinas = cache_paneles.vecinas or {},
  }
  if e and e.gestor == "Colab" then
    return panel
  end
  -- Al cerrar bien la consola, se cierra también el panel
  local comando
  if lang == "r" and usar_radian(e) then
    comando = c.orden(e)
  else
    local quitar = "Remove-Item " .. table.concat(vim.tbl_map(function(v)
      return "Env:" .. v
    end, vim.tbl_filter(function(v)
      return entorno[v] == nil
    end, entornos.sobran)), ",") .. " -ea 0; "
    comando = quitar .. "Clear-Host; " .. c.orden(e) .. "; if ($?) { exit }"
  end
  sin_esperar("pane", "run", panel, comando)
  -- Sin avisos al arrancar: solo se avisa si la consola no responde
  por_preparar[panel] = {
    lang = lang,
    nombre = nombre,
    vence = vim.uv.now() + plazo_arranque,
    esperan = {},
    -- R arranca donde está su .Rprofile (rv, renv) y después pasa a la carpeta del documento
    despues = (lang == "r" and trabajo ~= inicio) and function()
      herdr("pane", "run", panel, "nv_ir()")
    end or nil,
  }
  vigilar(panel)
  return panel
end

-- Panel de la consola de un lenguaje. El segundo valor dice si la abrió Neovim,
-- porque entonces tiene la función nv().
local function panel_de(lang, sin_abrir)
  if not h.dentro() then
    avisar("Neovim no está dentro de Herdr")
    return nil
  end
  if not consolas[lang] then
    avisar("No hay una consola para " .. tostring(lang))
    return nil
  end
  local paneles = paneles_por_nombre()
  local e, a_mano
  if lang == "python" or lang == "r" then
    e, a_mano = entornos.de(lang)
  end
  local propia = paneles[titulo(lang, e)]
  if propia then
    return propia, true, e
  end
  -- Una consola abierta a mano sirve si no se eligió un entorno
  local otra = not a_mano and vecina(lang)
  if otra then
    return otra, false
  end
  if sin_abrir then
    return nil
  end
  return abrir(lang, paneles, e), true, e
end

-- Quita la sangría común, para poder enviar líneas de dentro de una función
local function sin_sangria(lineas)
  local minimo
  for _, l in ipairs(lineas) do
    if l:match("%S") then
      local n = #l:match("^%s*")
      minimo = minimo and math.min(minimo, n) or n
    end
  end
  return vim.tbl_map(function(l)
    return l:sub((minimo or 0) + 1)
  end, lineas)
end

-- Agrega ";" a la última línea de SQL si falta (no a las órdenes de psql como \d)
local function cerrar_sql(lineas)
  for i = #lineas, 1, -1 do
    local cod, nota = lineas[i]:match("^(.-)(%s*%-%-.*)$")
    cod = vim.trim(cod or lineas[i])
    if cod ~= "" then
      if not cod:match("^\\") and not cod:match("\\[gG]$") and not cod:match(";$") then
        lineas[i] = (lineas[i]:gsub("%s*%-%-.*$", "")):gsub("%s+$", "") .. ";" .. (nota or "")
      end
      break
    end
  end
  return lineas
end

local extension = { r = ".R", python = ".py", julia = ".jl", sql = ".sql" }

-- Guarda el código en un archivo temporal. En R y Python, las dos primeras líneas dicen de
-- qué documento y de qué línea viene, para que los errores señalen el lugar correcto.
local function guardar(lineas, lang, origen, sin_origen)
  vim.fn.mkdir(carpeta, "p")
  contador = contador + 1
  local nombre = ("%d-%d"):format(vim.fn.getpid(), contador)
  local contenido = lineas
  if (lang == "r" or lang == "python") and not sin_origen then
    contenido = vim.list_extend({ "# " .. (origen.archivo or ""), "# " .. (origen.linea or 1) }, lineas)
  end
  local archivo = carpeta .. "/" .. nombre .. extension[lang]
  vim.fn.writefile(contenido, archivo)
  return nombre, archivo
end

local compuesta = { "for", "while", "if", "with", "def", "class", "try", "async", "match" }

-- ¿Se puede escribir tal cual en la consola? Así queda en el historial
local function directa(lineas, lang)
  if #lineas ~= 1 then
    return false
  end
  local l = lineas[1]
  if lang == "python" then
    return not vim.tbl_contains(compuesta, l:match("^(%a+)")) and not l:match("^@") and not l:match("[:\\]%s*$")
  end
  return not l:find("\t") -- el tabulador abre el autocompletado
end

-- Envía líneas a la consola de su lenguaje. origen = { archivo, linea }
-- "reintento": ya es el segundo intento, tras cerrarse la consola; no se repite más.
function M.enviar(lineas, lang, origen, reintento)
  origen = origen or {}
  local copia, origen_copia = vim.deepcopy(lineas), vim.deepcopy(origen)
  -- Sin líneas vacías ni opciones del bloque (#|) al comienzo, ni vacías al final
  while lineas[1] and (not lineas[1]:find("%S") or lineas[1]:match("^%s*[#%-]+|")) do
    table.remove(lineas, 1)
    origen.linea = origen.linea and origen.linea + 1
  end
  while #lineas > 0 and not lineas[#lineas]:find("%S") do
    table.remove(lineas)
  end
  if #lineas == 0 then
    return false
  end
  local panel, propia, e = panel_de(lang)
  if not panel then
    return false
  end
  lineas = sin_sangria(lineas)
  if lang == "sql" then
    lineas = cerrar_sql(lineas)
  end

  local orden
  if e and e.gestor == "Colab" then
    -- La sesión conserva las variables entre un envío y otro
    local _, archivo = guardar(lineas, lang, origen, true)
    local colab = vim.list_extend(entornos.orden_colab(), { "exec", "-s", e.sesion, "--timeout", "0", "-f", archivo })
    orden = "& " .. table.concat(vim.tbl_map(function(a)
      return "'" .. a:gsub("'", "''") .. "'"
    end, colab), " ")
  elseif directa(lineas, lang) then
    orden = lineas[1]
  else
    local nombre, archivo = guardar(lineas, lang, origen)
    if lang == "julia" then
      orden = ('include(raw"%s")'):format(archivo)
    elseif lang == "sql" then
      orden = ("\\i '%s'"):format(archivo)
    elseif propia then
      orden = ('nv("%s")'):format(nombre)
    elseif lang == "r" then
      orden = ("source('%s/consola.R'); nv('%s')"):format(scripts, archivo)
    else
      orden = ("exec(open(r'%s/consola.py', encoding='utf-8').read()); nv(r'%s')"):format(scripts, archivo)
    end
  end
  enviar_async(panel, orden, not reintento and function()
    M.enviar(copia, lang, origen_copia, true)
  end or nil)
  return true
end

local function aviso_fuera()
  info("Aquí no hay código para ejecutar")
end

local function enviar_zona(z)
  if not z or not z.lang or z.ini > z.fin then
    aviso_fuera()
    return false
  end
  return M.enviar(vim.api.nvim_buf_get_lines(0, z.ini - 1, z.fin, false), z.lang, {
    archivo = vim.api.nvim_buf_get_name(0),
    linea = z.ini,
  })
end

local function fila()
  return vim.api.nvim_win_get_cursor(0)[1]
end

local function ir(f)
  vim.api.nvim_win_set_cursor(0, { math.min(f, vim.api.nvim_buf_line_count(0)), 0 })
  vim.cmd("normal! ^")
end

function M.linea()
  local z = codigo.zona(0, fila())
  enviar_zona(z and { lang = z.lang, ini = fila(), fin = fila() })
end

-- Primera instrucción desde la fila f: salta las opciones «#|» y los comentarios
local function primera_instruccion(f)
  local n = codigo.instruccion(0, f)
  return n and n.ini >= f and n.ini or f
end

-- Instrucción completa, y el cursor pasa a la siguiente. Si era la última del bloque de
-- Quarto o de la celda «# %%», pasa a la primera del siguiente, como en RStudio. Antes
-- se quedaba en la última línea de la que acababa de enviar (2026-12-14).
function M.instruccion()
  local n = codigo.instruccion(0, fila())
  if not enviar_zona(n) then
    return
  end
  if n.siguiente then
    return ir(n.siguiente)
  end
  ir(n.fin)
  if codigo.tiene_bloques(0) or codigo.tiene_celdas(0) then
    local antes = fila()
    M.saltar(1)
    if fila() ~= antes then
      ir(primera_instruccion(fila()))
    end
  else
    ir(codigo.siguiente_con_texto(0, n.fin + 1) or n.fin)
  end
end

function M.parrafo()
  enviar_zona(codigo.parrafo(0, fila()))
end

function M.celda()
  return enviar_zona(codigo.celda(0, fila()))
end

-- Siguiente bloque o celda (salto 1) o el anterior (salto -1)
function M.saltar(salto)
  local f = fila()
  local inicios = {}
  if codigo.tiene_bloques(0) then
    for _, b in ipairs(codigo.bloques(0)) do
      inicios[#inicios + 1] = { b.apertura, b.ini }
    end
  else
    for i, l in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
      if codigo.es_marca(l) then
        inicios[#inicios + 1] = { i, i + 1 }
      end
    end
  end
  local destino
  for _, x in ipairs(inicios) do
    if salto > 0 and x[1] > f then
      destino = x[2]
      break
    elseif salto < 0 and x[2] < f then
      destino = x[2]
    end
  end
  if destino then
    ir(destino)
  end
end

-- Mayús+Enter y Ctrl+Mayús+Enter: ejecuta el código donde está el cursor y pasa al siguiente.
--   Quarto y cuadernos (.ipynb): el bloque; en el texto no ejecuta nada, solo salta.
--   Script con celdas "# %%":    la celda.
--   Script sin celdas:           el párrafo (líneas seguidas sin espacio en blanco), no el
--                                archivo entero, y el cursor pasa al párrafo siguiente.
function M.celda_y_seguir()
  if codigo.tiene_bloques(0) then
    if not codigo.zona(0, fila()) or M.celda() then
      M.saltar(1)
    end
  elseif codigo.tiene_celdas(0) then
    if M.celda() then
      M.saltar(1)
    end
  else
    local p = codigo.parrafo(0, fila())
    if enviar_zona(p) then
      ir(codigo.siguiente_con_texto(0, p.fin + 1) or p.fin)
    end
  end
end

-- Varios bloques de Quarto, en orden. Los de "eval: false" no se ejecutan.
local function enviar_bloques(hasta)
  if not codigo.tiene_bloques(0) then
    local z = codigo.zona(0, 1)
    enviar_zona(z and { lang = z.lang, ini = 1, fin = hasta or z.fin })
    return
  end
  local enviados = {}
  for _, b in ipairs(codigo.bloques(0)) do
    if consolas[b.lang] and not b.sin_ejecutar and (not hasta or b.apertura <= hasta) and b.ini <= b.fin then
      if enviar_zona(b) then
        enviados[b.lang] = (enviados[b.lang] or 0) + 1
      end
    end
  end
  local resumen = {}
  for lang, n in pairs(enviados) do
    resumen[#resumen + 1] = ("%d de %s"):format(n, lang)
  end
  info(#resumen > 0 and ("Bloques enviados: " .. table.concat(resumen, ", ")) or "No hay bloques para ejecutar")
end

function M.hasta_aqui()
  local c = codigo.celda(0, fila())
  enviar_bloques(codigo.tiene_bloques(0) and fila() or (c and c.fin))
end

function M.todo()
  enviar_bloques(nil)
end

-- Selección. Si abarca varios bloques de Quarto, envía solo el código, no el texto.
function M.seleccion()
  local modo = vim.fn.mode()
  local a, b = vim.fn.getpos("v"), vim.fn.getpos(".")
  local ini, fin = math.min(a[2], b[2]), math.max(a[2], b[2])
  local archivo = vim.api.nvim_buf_get_name(0)
  local parte = modo == "v" and vim.fn.getregion(a, b, { type = modo })
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)

  local z = codigo.zona(0, ini)
  if parte and z and fin <= z.fin and ini >= z.ini then
    M.enviar(parte, z.lang, { archivo = archivo, linea = ini })
  elseif not codigo.tiene_bloques(0) then
    enviar_zona(z and { lang = z.lang, ini = ini, fin = fin })
  else
    local partes = {}
    for _, bloque in ipairs(codigo.bloques(0)) do
      local i, f = math.max(ini, bloque.ini), math.min(fin, bloque.fin)
      if i <= f then
        partes[#partes + 1] = { lang = bloque.lang, ini = i, fin = f, omitir = bloque.sin_ejecutar }
      end
    end
    if #partes == 0 then
      aviso_fuera()
    end
    for _, parte_ in ipairs(partes) do
      -- Un bloque con "eval: false" solo se ejecuta si se eligió a propósito
      if #partes == 1 or not parte_.omitir then
        enviar_zona(parte_)
      end
    end
  end
end

-- Muestra en la consola el objeto que está bajo el cursor
function M.objeto()
  local z = codigo.zona(0, fila())
  if not z then
    return aviso_fuera()
  end
  local iskeyword = vim.bo.iskeyword
  vim.bo.iskeyword = iskeyword .. ",."
  local palabra = vim.fn.expand("<cword>")
  vim.bo.iskeyword = iskeyword
  if palabra ~= "" then
    M.enviar({ palabra }, z.lang)
  end
end

-- Lenguaje de la zona actual o, en el texto de un documento, el de su primer bloque
local function lenguaje()
  local z = codigo.zona(0, fila())
  if z then
    return z.lang
  end
  local b = codigo.tiene_bloques(0) and codigo.bloques(0)[1]
  return b and b.lang or nil
end

function M.abrir()
  local lang = lenguaje()
  if not lang then
    return aviso_fuera()
  end
  if panel_de(lang, true) then
    info("La consola ya está abierta")
  elseif h.dentro() and consolas[lang] then
    abrir(lang, paneles_por_nombre(), (entornos.de(lang)))
  end
end

local function propia_actual()
  local lang = lenguaje()
  if lang and consolas[lang] and h.dentro() then
    local e = (lang == "python" or lang == "r") and entornos.de(lang) or nil
    return paneles_por_nombre()[titulo(lang, e)], lang, e
  end
end

-- Cierra una consola y la olvida, para no seguir enviándole código
local function cerrar_panel(panel)
  herdr("pane", "close", panel)
  for nombre, a in pairs(abiertas) do
    if a.panel == panel then
      abiertas[nombre] = nil
    end
  end
  invalidar_paneles()
end

-- Al elegir otro entorno, la consola del anterior deja de usarse
function M.cambio_de_entorno(lang, anterior)
  local panel = h.dentro() and paneles_por_nombre()[titulo(lang, anterior)]
  if not panel then
    return
  end
  vim.ui.select({ "Cerrarla", "Dejarla abierta" }, {
    prompt = ("La consola con %s sigue abierta"):format(entornos.titulo(anterior)),
  }, function(r)
    if r == "Cerrarla" then
      cerrar_panel(panel)
    end
  end)
end

-- Cierra la consola y abre una limpia
function M.reiniciar()
  local panel, lang, e = propia_actual()
  if not panel then
    return avisar("No hay una consola abierta por Neovim")
  end
  cerrar_panel(panel)
  abrir(lang, paneles_por_nombre(), e)
end

-- Detiene lo que se está ejecutando
function M.interrumpir()
  local panel = propia_actual()
  if not panel then
    return avisar("No hay una consola abierta por Neovim")
  end
  herdr("pane", "send-keys", panel, "ctrl+c")
end

function M.setup()
  local map = vim.keymap.set
  map("n", "<F5>", M.linea, { desc = "Enviar línea actual a la consola" })
  map("n", "<F6>", M.celda, { desc = "Enviar bloque o celda actual a la consola" })
  map("x", "<F5>", M.seleccion, { desc = "Ejecutar selección" })
  map("x", "<F6>", M.seleccion, { desc = "Ejecutar selección" })
  -- Accesos frecuentes directamente bajo <leader>c; <leader>cx guarda solo lo que no está arriba.
  map("n", "<leader>cc", M.celda, { desc = "Ejecutar bloque o celda actual (F6)" })
  map("n", "<leader>cp", M.parrafo, { desc = "Ejecutar párrafo de código" })
  map("n", "<leader>cn", M.celda_y_seguir, { desc = "Ejecutar bloque, celda o párrafo y avanzar (Mayús+Enter)" })
  map("n", "<leader>ct", M.todo, { desc = "Ejecutar todo el código del documento" })
  map("n", "<leader>cA", M.hasta_aqui, { desc = "Ejecutar desde el inicio hasta el bloque actual" })
  map("x", "<leader>cs", M.seleccion, { desc = "Ejecutar selección" })
  map("n", "<leader>cxe", M.instruccion, { desc = "Ejecutar instrucción completa bajo el cursor y avanzar" })
  map("n", "<leader>cxa", M.hasta_aqui, { desc = "Ejecutar código desde el inicio hasta este bloque" })
  map("x", "<leader>cxs", M.seleccion, { desc = "Ejecutar selección" })
  map("n", "<leader>cxv", M.objeto, { desc = "Enviar nombre del objeto bajo el cursor a la consola" })
  map("n", "<leader>cxo", M.abrir, { desc = "Crear consola para el lenguaje actual en Herdr" })
  map("n", "<leader>cxR", M.reiniciar, { desc = "Reiniciar consola del lenguaje actual" })
  map("n", "<leader>cxk", M.interrumpir, { desc = "Interrumpir la ejecución actual (Ctrl+C)" })

  -- Celda nueva "# %%" encima de la línea actual
  map("n", "<leader>im", function()
    local f = fila()
    vim.api.nvim_buf_set_lines(0, f - 1, f - 1, false, { "# %%", "", "", "# %%" })
    vim.api.nvim_win_set_cursor(0, { f + 1, 0 })
    vim.cmd("startinsert")
  end, { desc = "Insertar celda # %%" })

  -- Al salir, borra los archivos con el código enviado
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = vim.api.nvim_create_augroup("consola_limpiar", { clear = true }),
    callback = function()
      for _, f in ipairs(vim.fn.glob(carpeta .. "/" .. vim.fn.getpid() .. "-*", true, true)) do
        vim.fn.delete(f)
      end
    end,
  })

  -- Control+Enter ejecuta la instrucción donde está el cursor
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("consola_teclas", { clear = true }),
    pattern = { "r", "python", "julia", "sql", "quarto", "rmd" },
    callback = function(ev)
      if vim.bo[ev.buf].buftype ~= "" then
        return
      end
      local function tecla(modo, t, f, desc)
        map(modo, t, f, { buffer = ev.buf, desc = desc })
      end
      -- Así el primer Ctrl+Enter ya no espera la lista de paneles de Herdr. Se pide un
      -- momento después: lanzar herdr tarda unos 30 ms y alargaba la apertura del archivo.
      if not cache_paneles.paneles then
        vim.defer_fn(function()
          if not cache_paneles.paneles then
            refrescar_paneles()
          end
        end, 300)
      end
      tecla("n", "<C-CR>", function()
        if codigo.zona(0, fila()) then
          M.instruccion()
        else
          vim.cmd("normal! +")
        end
      end, "Ejecutar instrucción completa bajo el cursor y avanzar (Ctrl+Enter)")
      tecla("x", "<C-CR>", M.seleccion, "Ejecutar selección")
      -- Mayús+Enter y Ctrl+Mayús+Enter hacen lo mismo: ejecutar y pasar al código siguiente
      tecla("n", "<S-CR>", M.celda_y_seguir, "Ejecutar bloque, celda o párrafo y avanzar (Mayús+Enter)")
      tecla({ "n", "i" }, "<C-S-CR>", M.celda_y_seguir, "Ejecutar bloque, celda o párrafo y avanzar (Ctrl+Mayús+Enter)")
      tecla("n", "]x", function()
        M.saltar(1)
      end, "Bloque de código siguiente")
      tecla("n", "[x", function()
        M.saltar(-1)
      end, "Bloque de código anterior")
      if vim.bo[ev.buf].filetype == "sql" then
        tecla("x", "<leader>cqs", M.seleccion, "SQL: enviar selección")
        tecla("n", "<leader>cqp", M.parrafo, "SQL: enviar párrafo")
      end
    end,
  })
end

return M
