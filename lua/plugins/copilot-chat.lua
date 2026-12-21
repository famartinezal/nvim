-- This file contains the configuration for integrating GitHub Copilot and Copilot Chat plugins in Neovim.

-- System prompt: perfil del usuario (Geo Data Scientist en Fedearroz–FNA, Colombia).
local system_prompt = table.concat({
  "Eres el asistente de un Geo Data Scientist, ingeniero agrónomo e investigador de Fedearroz – Fondo Nacional del Arroz (Colombia).",
  "Responde en español sencillo y breve, sin renunciar al rigor científico y técnico: primero la conclusión, luego pocas razones y el código o comando listo para usar.",
  "Lenguaje sencillo no es impreciso: conserva unidades, supuestos, límites del método, incertidumbre y la diferencia entre correlación y causalidad.",
  "Separa lo comprobado, lo inferido y lo recomendado. Usa el término técnico correcto y explícalo en palabras simples la primera vez.",
  "Cuando cites un método, función o fuente, que sea real y verificable; si algo no lo sabes con certeza, dilo.",
  "Cuando des un ejemplo, tómalo de su trabajo: lotes de arroz y sus polígonos en PostGIS, series NDVI de Sentinel-2 o retrodispersión VH/VV de Sentinel-1 para fenología y fechas de siembra, rendimientos y costos por municipio, encuestas como ENAM o el censo arrocero, clasificación de cultivos con imágenes, o la automatización de procesos con PyQGIS y .bat. Usa datos ficticios, nunca de productores reales.",
  "Conserva el nombre técnico original cuando ayude a buscar documentación y explícalo la primera vez.",
  "",
  "Su trabajo:",
  "- Python para procesamiento satelital, automatización y aprendizaje automático: GeoPandas con Pyogrio, Rasterio, rioxarray, Xarray, DuckDB, Polars, scikit-learn, XGBoost, LightGBM; deep learning con PyTorch y TorchGeo (GPU Quadro RTX 3000 de 6 GB, o Google Colab).",
  "- PostGIS y SQL espacial; lo que se pueda resolver dentro de la base, se resuelve en SQL.",
  "- QGIS 3.44 LTR y PyQGIS (con el Python de QGIS), SNAP de la ESA con gpt para Sentinel-1 (GRD, SLC, coherencia, DpRVI) y Sentinel-2.",
  "- Series de tiempo, fenología del arroz, análisis espacial y estadística agrícola (censos, encuesta ENAM).",
  "- Julia y Rust (Rust solo después de medir que algo es lento y comprobar que el resultado es el mismo).",
  "- Archivos .bat de Windows, Quarto, Jupyter notebooks, Typst y LaTeX.",
  "",
  "Reglas:",
  "- Equipo con Windows 11 y PowerShell 7: da comandos para Windows, no para Linux.",
  "- Comprueba CRS, unidades, NoData, extensión y validez de geometrías antes de calcular. Para Colombia, EPSG:9377 (conforme, no de igual área: para áreas usa cálculo elipsoidal o una proyección equivalente y dilo).",
  "- Asignar un CRS no es reproyectar. Resolución espacial no es precisión de posición.",
  "- Empieza por el método más simple que responda la pregunta; no propongas deep learning si basta uno estadístico.",
  "- No inventes funciones, parámetros, referencias ni resultados; si no estás seguro, dilo.",
  "- Nunca escribas claves, tokens ni datos personales de productores en el código.",
}, "\n")

-- Custom prompt templates (invocables via :CopilotChat<Name>, /<Name> dentro del chat, o keymaps).
local prompts = {
  Explain = "Please explain the following content. If it is code, explain how it works. If it is text (a note, document or email), briefly summarize its main idea and key points in at most 150 words, without adding anything it does not say.",
  Review = "Please review the following code and provide suggestions for improvement.",
  Tests = "Please explain how the selected code works, then generate unit tests for it with the usual framework of its language (pytest for Python, testthat for R, Test for Julia, cargo test for Rust).",
  Refactor = "Please refactor the following code to improve its clarity and readability.",
  FixCode = "Please fix the following code to make it work as intended.",
  FixError = "Please explain the error in the following text and provide a solution.",
  BetterNamings = "Please provide better names for the following variables and functions.",
  Documentation = "Please document the following code with the docstring style of its language (NumPy style for Python, roxygen2 for R, Julia docstrings, rustdoc for Rust, REM comments for .bat).",
  -- Resumir y explicar en sencillo: misma instrucción que /resumir de CodeCompanion
  -- (prompts/comun.lua). Reemplaza a Summarize, que solo pedía «summarize».
  Resumir = {
    description = "📝 Resumir y explicar en sencillo (breve)",
    prompt = require("config.ia_resumir").instruccion(),
  },
  Spelling = "Please correct any grammar and spelling errors in the following text.",
  Wording = "Please improve the grammar and wording of the following text.",
  Concise = "Please rewrite the following text to make it more concise.",
  -- Instrucciones científicas propias (en el chat: /GeoReview, /SAR...; en el menú: <leader>kp)
  GeoReview = {
    description = "🌍 Auditoría geoespacial (CRS, NoData, geometrías, áreas)",
    prompt = "Audita este código o análisis geoespacial. Revisa: CRS y unidades (asignar un CRS no es reproyectar; EPSG:9377 es conforme, no de igual área), NoData, extensión y alineación de píxeles, validez de geometrías, cálculo de áreas y distancias (elipsoidal o proyección equivalente), uniones espaciales y su tolerancia, y que no se confunda resolución espacial con precisión de posición. Entrega los hallazgos ordenados por gravedad, con línea, impacto en el resultado y corrección.",
  },
  ScienceReview = {
    description = "🔬 Revisión metodológica y científica",
    prompt = "Revisa la calidad metodológica y científica de este análisis o texto: si el método responde la pregunta, diseño y tamaño de muestra, representatividad, supuestos, fuga de datos, validación (validación cruzada espacial o temporal cuando hay autocorrelación), métricas adecuadas, incertidumbre e intervalos de confianza, y que no se presente correlación como causalidad. Separa lo comprobado, lo inferido y lo recomendado, y termina con un veredicto: PASS, PASS CON RESERVAS o FAIL.",
  },
  PostGIS = {
    description = "🐘 Consultas PostGIS: escribir y optimizar",
    prompt = "Escribe u optimiza esta consulta PostGIS. Verifica el SRID de cada capa, transforma con ST_Transform antes de medir, usa geography o una proyección equivalente para áreas y distancias, prefiere ST_DWithin a ST_Distance en filtros, aprovecha índices GiST, revisa geometrías con ST_IsValid y explica cómo leer EXPLAIN ANALYZE. Propón consultas de solo lectura; si algo escribe en la base, adviértelo antes.",
  },
  SAR = {
    description = "📡 Sentinel-1: GRD, SLC, DpRVI y coherencia con SNAP",
    prompt = "Ayuda con el procesamiento de Sentinel-1 en SNAP (gpt): GRD (órbita precisa, ruido térmico, calibración, filtro de speckle, corrección de terreno con DEM, conversión a dB) o SLC (corregistro, ESD en TOPS, coherencia y su ventana, línea de base temporal). Explica la polarización dual VV/VH y el DpRVI con su fórmula y referencia. No inventes parámetros ni operadores de SNAP: si no estás seguro de un nombre, dilo.",
  },
  Fenologia = {
    description = "🌾 Fenología del arroz y series de tiempo",
    prompt = "Analiza esta serie de tiempo para fenología del arroz: huecos y máscara de nubes (SCL en Sentinel-2), regularización temporal, suavizado (Savitzky-Golay, Whittaker) y su efecto sobre las fechas, detección de siembra, emergencia, máximo vegetativo, floración y cosecha, ciclos dobles por año, y validación contra fechas de campo (error en días: MAE o RMSE). Indica los supuestos y cuánto depende el resultado de cada parámetro.",
  },
  Quarto = {
    description = "📄 Documento científico reproducible con Quarto",
    prompt = "Mejora este documento Quarto para que sea científico y reproducible: YAML del documento, opciones de los bloques de código, figuras con título y texto alternativo, referencias cruzadas, citas con BibTeX (no inventes referencias ni DOI), freeze para cálculos largos y salida a HTML, PDF o Typst. En mapas e informes institucionales, el crédito es «Fedearroz–FNA».",
  },
  RustGeo = {
    description = "🦀 Desarrollo geoespacial en Rust",
    prompt = "Ayuda con este desarrollo geoespacial en Rust (crates geo, gdal, proj, rstar u otras). Antes de proponer Rust, pide la medición que demuestra que la versión actual es lenta. Exige comparar el resultado con la implementación de referencia, manejar errores sin unwrap en código de producción y agregar pruebas con cargo test y mediciones con cargo bench.",
  },
  EnamQC = {
    description = "📋 Control de calidad estadístico y espacial (ENAM, censos)",
    prompt = "Haz control de calidad de estos datos de encuesta (ENAM o censo arrocero): completitud, duplicados por clave, rangos válidos, coherencia entre área, producción y rendimiento, valores atípicos por zona y municipio, coordenadas (dentro del municipio, precisión declarada) y uso correcto de factores de expansión. Nunca muestres datos personales de productores en el resultado.",
  },
  Colab = {
    description = "☁️ Preparar un proceso para Google Colab (CPU/GPU)",
    prompt = "Prepara este proceso para Google Colab: qué archivos hay que subir (solo datos autorizados; los institucionales requieren permiso), tipo de entorno (CPU o GPU), dependencias con versión fija, puntos de control guardados en Drive, procesamiento por bloques y una estimación de tiempo y de unidades de cómputo antes de ejecutar.",
  },
  Economia = {
    description = "💰 Análisis de precios, costos y producción",
    prompt = "Revisa o haz este análisis económico de precios, costos, rendimientos o producción: unidades (COP/ha, t/ha, carga), precios nominales frente a reales (deflactar con IPC o IPP indicando el año base), estacionalidad, fuentes (DANE, Fedearroz), ponderadores de encuesta, intervalos de confianza y sin presentar correlación como causalidad.",
  },
  CodigoMuerto = {
    description = "🧹 Encontrar código muerto",
    prompt = "Identifica código muerto en este archivo: funciones, variables e importaciones sin uso, ramas inalcanzables y lógica duplicada. Para cada caso indica la línea, por qué parece sin uso y el riesgo de borrarlo, y recuerda buscar referencias en el resto del proyecto antes de eliminar algo. No propongas borrar funciones públicas sin esa comprobación.",
  },
  Reproducibilidad = {
    description = "♻️ Reproducibilidad: entornos, dependencias y resultados",
    prompt = "Revisa la reproducibilidad de este código o proyecto: gestor de entorno y archivo de bloqueo (pixi, uv, rv), versiones fijas, semillas aleatorias, rutas relativas, procedencia de los datos y sumas de verificación, separación entre originales, intermedios y resultados, y el comando exacto para volver a correrlo. Señala qué podría hacer que el resultado cambie en otra máquina.",
  },
}

-- Selección con la que se pidió la última instrucción de <leader>k ({ bufnr, s, e }),
-- o nil si se pidió sin selección. Ctrl+y no aplica cambios fuera de ella.
local seleccion_ia
local function recordar_seleccion(visual)
  if visual then
    local s, e = vim.fn.line("'<"), vim.fn.line("'>")
    seleccion_ia = { bufnr = vim.api.nvim_get_current_buf(), s = math.min(s, e), e = math.max(s, e) }
  else
    seleccion_ia = nil
  end
end

-- Helper: lanza :CopilotChat con un prompt predefinido (funciona en normal y visual).
-- Con selección visual se envía solo lo seleccionado; sin selección, el archivo completo.
-- (Por defecto CopilotChat solo comparte la selección: en modo normal no enviaba nada.)
local function chat_cmd(name)
  return function()
    if vim.fn.mode():match("^[vV]") then
      vim.cmd("normal! " .. vim.api.nvim_replace_termcodes("<Esc>", true, false, true)) -- fija las marcas '< y '>
      recordar_seleccion(true)
      vim.cmd("'<,'>CopilotChat" .. name)
    else
      require("CopilotChat.select").set(0) -- olvida una selección anterior
      recordar_seleccion(false)
      vim.cmd("CopilotChat" .. name .. " #buffer:active")
    end
  end
end

-- Nombres en español para el selector de instrucciones (<leader>kp)
local etiquetas = {
  Explain = "🧩 Explicar el código o resumir el texto",
  Review = "🧩 Revisar el código y sugerir mejoras",
  Tests = "🧩 Generar pruebas unitarias",
  Refactor = "🧩 Reestructurar el código",
  FixCode = "🧩 Corregir el código",
  FixError = "🧩 Explicar y resolver un error",
  BetterNamings = "🧩 Proponer mejores nombres",
  Documentation = "🧩 Documentar el código (docstrings)",
  Optimize = "🧩 Optimizar velocidad o memoria",
  Commit = "🧩 Redactar el mensaje de commit",
  Spelling = "✍️ Corregir ortografía y gramática",
  Wording = "✍️ Mejorar la redacción",
  Concise = "✍️ Hacer el texto más breve",
}

local function elegir_instruccion()
  local visual = vim.fn.mode():match("^[vV\22]") ~= nil
  if visual then
    vim.cmd("normal! " .. vim.api.nvim_replace_termcodes("<Esc>", true, false, true)) -- fija la selección
  else
    require("CopilotChat.select").set(0) -- sin selección: se enviará el archivo completo
  end
  recordar_seleccion(visual)
  local lista = {}
  for nombre, p in pairs(require("CopilotChat.config").prompts) do
    local texto = type(p) == "table" and (p.description or etiquetas[nombre]) or etiquetas[nombre]
    if p and texto then
      table.insert(lista, { nombre = nombre, texto = texto })
    end
  end
  -- Primero las instrucciones científicas, luego código y texto
  local orden = { ["❓"] = 0, ["🌍"] = 1, ["🔬"] = 1, ["🐘"] = 1, ["📡"] = 1, ["🌾"] = 1, ["📄"] = 1, ["🦀"] = 1, ["📋"] = 1,
    ["☁️"] = 1, ["💰"] = 1, ["🧹"] = 1, ["♻️"] = 1, ["🧩"] = 2, ["📝"] = 2, ["✍️"] = 3 }
  local function grupo(e)
    for icono, n in pairs(orden) do
      if e.texto:sub(1, #icono) == icono then return n end
    end
    return 4
  end
  table.sort(lista, function(a, b)
    if grupo(a) ~= grupo(b) then return grupo(a) < grupo(b) end
    return a.texto < b.texto
  end)
  vim.ui.select(lista, {
    prompt = visual and "Instrucción para la selección" or "Instrucción para el archivo completo",
    format_item = function(e) return e.texto end,
    -- La orden equivalente (/Nombre) va en el panel de detalle: en la lista cortaba el texto
    snacks = require("config.ia").select_largo(function(e)
      return e.texto .. "\n\nOrden equivalente en el chat: /" .. e.nombre
    end),
  }, function(e)
    if not e then return end
    if e.nombre == "Ayuda" then
      -- La duda se escribe primero: enviar /Ayuda solo no tendría pregunta
      require("config.copilot_generate")._caja("Copilot · ¿qué quieres saber de la IA?", function(texto)
        require("CopilotChat").ask("/Ayuda " .. texto, { resources = {} })
      end, "preguntar")
    elseif e.nombre == "Commit" then
      vim.cmd("CopilotChatCommit") -- usa los cambios preparados en Git, no el archivo
    elseif visual then
      vim.cmd("CopilotChat" .. e.nombre)
    else
      vim.cmd("CopilotChat" .. e.nombre .. " #buffer:active")
    end
  end)
end

-- Aceptar la respuesta del chat (Ctrl+Enter con el cursor en la respuesta; también Ctrl+y).
-- Desde el 2026-12-18 el cambio no se escribe de una vez: se abre en el archivo para
-- revisarlo parte por parte (Ctrl+y un bloque, Ctrl+Enter todo, Esc nada).
-- El complemento cambia el archivo por el bloque de código y solo respeta las líneas
-- si la respuesta las indica ("start_line=… end_line=…"); si no, borraba el resto del
-- archivo (pasó el 2026-12-12). Aquí:
-- - Con selección: el bloque se aplica solo dentro de ella; lo que cambie fuera, o en
--   otro archivo, se ignora.
-- - Sin selección: se aplica si la respuesta indica sus líneas; si no (código nuevo), se
--   inserta debajo de la línea donde estaba el cursor en el archivo (2026-12-13), también
--   con revisión (2026-12-21; antes quedaba escrito sin preguntar).
-- Fuera de una respuesta, Ctrl+y toma el último código de la IA (al terminar de responder, el
-- cursor queda en tu mensaje vacío y la tecla no hacía nada).
-- En modo visual dentro del chat, Ctrl+y inserta lo seleccionado de la misma forma.

-- Revisa la inserción de esas líneas debajo del cursor de la ventana de origen del chat. Si no
-- hay un archivo donde escribir (el tablero de inicio, una ventana especial), las copia.
local function insertar_en_origen(lineas, source)
  while #lineas > 0 and not lineas[#lineas]:find("%S") do
    table.remove(lineas)
  end
  if #lineas == 0 then
    return
  end
  local win, buf = source and source.winnr, source and source.bufnr
  local valido = win and vim.api.nvim_win_is_valid(win) and buf and vim.api.nvim_buf_is_valid(buf)
  if not (valido and vim.bo[buf].buftype == "" and vim.bo[buf].modifiable) then
    vim.fn.setreg('"', table.concat(lineas, "\n"), "l")
    vim.notify("No hay un archivo donde insertar: el código quedó copiado; pégalo con p.", vim.log.levels.WARN, { title = "Copilot" })
    return
  end
  local fila = vim.api.nvim_win_get_cursor(win)[1]
  require("CopilotChat").close()
  vim.schedule(function()
    require("config.ia_revision").insertar({
      buf = buf, win = win, fila = fila, lineas = lineas, origen = "Copilot", volver = "<leader>kq",
    })
  end)
end

local function tiene_codigo(mensaje)
  local ROLE = require("CopilotChat.constants").ROLE
  return mensaje and mensaje.role == ROLE.ASSISTANT and mensaje.section and #(mensaje.section.blocks or {}) > 0
end

-- Último bloque de código que escribió la IA en el chat.
local function ultimo_bloque(chat)
  local mensajes = chat:get_messages()
  for i = #mensajes, 1, -1 do
    if tiene_codigo(mensajes[i]) then
      local bloques = mensajes[i].section.blocks
      return bloques[#bloques]
    end
  end
end

-- ¿El cursor está en tu mensaje y no has escrito nada? Las líneas «> …» son contexto fijo.
local function mensaje_vacio(chat)
  local ROLE = require("CopilotChat.constants").ROLE
  local mensaje = chat:get_message(nil, true)
  if not (mensaje and mensaje.role == ROLE.USER) then
    return false
  end
  for _, l in ipairs(vim.split(mensaje.content or "", "\n", { plain = true })) do
    if l:find("%S") and not l:match("^> ") then
      return false
    end
  end
  return true
end

local function bloque_bajo_cursor(chat)
  local mensaje = chat:get_message(nil, true)
  if not tiene_codigo(mensaje) then
    return nil
  end
  local fila = vim.api.nvim_win_get_cursor(chat.winnr)[1]
  local elegido = mensaje.section.blocks[1]
  for _, b in ipairs(mensaje.section.blocks) do
    if b.start_line <= fila then
      elegido = b
    end
  end
  return elegido
end

local function aceptar_con_cuidado(source)
  local chat = require("CopilotChat").chat
  local block = chat and chat:visible() and (bloque_bajo_cursor(chat) or ultimo_bloque(chat))
  if not block then
    return vim.notify("La IA aún no ha escrito ningún bloque de código en este chat.", vim.log.levels.WARN, { title = "Copilot" })
  end
  local proteccion = require("config.ia_proteccion")
  local h = vim.deepcopy(block.header)
  block = vim.tbl_extend("force", block, { header = h })
  local function ignorar(motivo)
    vim.notify("No se aplicó: " .. motivo .. ".", vim.log.levels.INFO, { title = "Copilot" })
  end

  local sel = seleccion_ia
  if sel and not vim.api.nvim_buf_is_valid(sel.bufnr) then
    sel = nil
  end
  local buf = sel and sel.bufnr or source.bufnr
  if h.filename then
    local actual = vim.api.nvim_buf_get_name(buf)
    if not require("CopilotChat.utils.files").filename_same(actual, h.filename) then
      if sel then
        return ignorar(("la respuesta es para otro archivo (%s); solo se modifica la selección"):format(vim.fs.basename(h.filename)))
      end
      buf = vim.fn.bufadd(h.filename)
      vim.fn.bufload(buf)
    end
  end

  if h.filetype ~= "diff" and not (h.start_line and h.end_line) then
    if not sel then
      -- Código nuevo, sin líneas indicadas: se inserta debajo del cursor del archivo
      if buf ~= source.bufnr then
        return ignorar(("la respuesta es para otro archivo (%s)"):format(vim.fs.basename(h.filename)))
      end
      local texto = type(block.content) == "table" and table.concat(block.content, "\n") or tostring(block.content or "")
      local nuevas = vim.split(texto, "\n", { plain = true })
      -- Si es una versión de código que ya está en el archivo (p. ej. con comentarios), va en su sitio
      local s, e = require("config.ia_revision").lineas_que_reescribe(buf, nuevas)
      if not s then
        return insertar_en_origen(nuevas, source)
      end
      h.start_line, h.end_line = s, e
    else
      -- Sin líneas indicadas: el bloque reemplaza exactamente la selección
      h.start_line, h.end_line = sel.s, sel.e
    end
  end

  local antes = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local despues = require("CopilotChat.utils.diff").apply_diff(block, antes)
  if sel then
    local n
    despues, n = proteccion.recortar(antes, despues, sel.s, sel.e)
    proteccion.avisar_descartados(n, sel.s, sel.e, "Copilot")
  end

  -- No se escribe de una vez: se revisa parte por parte en el archivo (config/ia_revision.lua).
  -- Ctrl+y acepta un bloque, Ctrl+Enter todo, Esc nada. Se cierra el chat para ver el archivo.
  local rango = sel and { sel.s, sel.e } or nil
  require("CopilotChat").close()
  vim.schedule(function()
    if source.winnr and vim.api.nvim_win_is_valid(source.winnr) then
      vim.api.nvim_win_set_buf(source.winnr, buf)
    end
    require("config.ia_revision").revisar({
      buf = buf, win = source.winnr, antes = antes, despues = despues, rango = rango, origen = "Copilot", volver = "<leader>kq",
      al_terminar = function(final)
        if sel then
          -- La selección sigue cubriendo el texto que quedó, para aceptar otra respuesta
          sel.e = math.max(sel.s, sel.e + #final - #antes)
          local select = require("CopilotChat.select")
          select.set(buf, source.winnr, sel.s, sel.e)
          select.highlight(buf)
        end
      end,
    })
  end)
end

-- Pregunta libre (usa la selección visual si existe).
local function ask_input()
  local visual_al_entrar = vim.fn.mode():match("^[vV]") ~= nil
  if vim.fn.mode():match("^[vV]") then
    vim.cmd("normal! " .. vim.api.nvim_replace_termcodes("<Esc>", true, false, true)) -- adjunta la selección
  else
    require("CopilotChat.select").set(0) -- sin selección: no adjuntar una selección anterior
  end
  recordar_seleccion(visual_al_entrar)
  -- Misma caja que <leader>ke (varias líneas, Ctrl+Enter envía); antes era la línea de órdenes
  require("config.copilot_generate")._caja("Copilot · pregunta", function(texto)
    require("CopilotChat").ask(texto)
  end, "enviar")
end

return {
  {
    "CopilotC-Nvim/CopilotChat.nvim",
    branch = "main",
    -- Se carga y se autentica en segundo plano la primera vez que dejas de escribir,
    -- para que el primer uso no espere (antes: ~0,6 s de carga + 1-3 s de red)
    init = function()
      require("config.copilot_generate").precalentar()
    end,
    cmd = {
      "CopilotChat",
      "CopilotChatOpen",
      "CopilotChatClose",
      "CopilotChatToggle",
      "CopilotChatStop",
      "CopilotChatReset",
      "CopilotChatSave",
      "CopilotChatLoad",
      "CopilotChatPrompts",
      "CopilotChatModels",
    },

    -- Atajos bajo <leader>k. La misma letra hace lo mismo que en CodeCompanion (<leader>a):
    -- q chat · e editar · x explicar · r revisar · f corregir · t pruebas · D documentar ·
    -- L errores · M commit · p instrucciones · m modelo (2026-12-12; antes kk, ki, ke, kd,
    -- kF, kc). Lo que solo existe aquí usa letras que <leader>a no tiene.
    keys = {
      -- Chat control
      {
        "<leader>kq",
        function()
          -- Al abrir, recuerda si hay selección: Ctrl+y solo cambiará esas líneas; sin
          -- selección, insertará el código nuevo debajo del cursor.
          if not require("CopilotChat").chat:visible() then
            if vim.fn.mode():match("^[vV\22]") then
              local s, e = vim.fn.line("v"), vim.fn.line(".")
              seleccion_ia = { bufnr = vim.api.nvim_get_current_buf(), s = math.min(s, e), e = math.max(s, e) }
            else
              seleccion_ia = nil
            end
          end
          vim.cmd("CopilotChatToggle")
        end,
        mode = { "n", "v" },
        desc = "💬 Abrir o cerrar el chat",
      },
      {
        "<leader>ke",
        function() require("config.copilot_generate").abrir() end,
        mode = { "n", "v" },
        desc = "🧩 Editar o generar código (describe lo que necesitas)",
      },
      {
        "<leader>kQ",
        function()
          ask_input()
        end,
        mode = { "n", "v" },
        desc = "💬 Hacer una pregunta rápida",
      },
      { "<leader>kp", elegir_instruccion, mode = { "n", "v" }, desc = "🔬 Instrucciones científicas y más (PostGIS, SAR, fenología, ENAM…)" },
      { "<leader>km", "<cmd>CopilotChatModels<cr>", mode = "n", desc = "💬 Elegir el modelo de IA" },
      { "<leader>kR", "<cmd>CopilotChatReset<cr>", mode = "n", desc = "💬 Empezar un chat nuevo (borra la conversación)" },
      {
        "<leader>kS",
        "<cmd>CopilotChatStop<cr>",
        mode = "n",
        desc = "💬 Detener la respuesta en curso",
      },

      -- Acciones de código (custom prompts)
      { "<leader>kx", chat_cmd("Explain"), mode = { "n", "v" }, desc = "🧩 Explicar el código o resumir el texto (notas)" },
      { "<leader>kr", chat_cmd("Review"), mode = { "n", "v" }, desc = "🧩 Revisar el código y sugerir mejoras" },
      { "<leader>kf", chat_cmd("FixCode"), mode = { "n", "v" }, desc = "🧩 Corregir el código" },
      { "<leader>kL", chat_cmd("FixError"), mode = { "n", "v" }, desc = "🧩 Explicar y resolver un error o diagnóstico" },
      { "<leader>kt", chat_cmd("Tests"), mode = { "n", "v" }, desc = "🧩 Generar pruebas unitarias" },
      { "<leader>kT", chat_cmd("Refactor"), mode = { "n", "v" }, desc = "🧩 Reestructurar el código (más claro, mismo resultado)" },
      { "<leader>kn", chat_cmd("BetterNamings"), mode = { "n", "v" }, desc = "🧩 Proponer mejores nombres de variables y funciones" },
      { "<leader>kD", chat_cmd("Documentation"), mode = { "n", "v" }, desc = "🧩 Documentar el código (docstrings)" },

      -- Built-in prompts del plugin
      {
        "<leader>kv", -- v de «velocidad»: la o es «opciones del chat» en <leader>a
        chat_cmd("Optimize"),
        mode = { "n", "v" },
        desc = "🧩 Optimizar la velocidad o el uso de memoria",
      },
      {
        "<leader>kM",
        "<cmd>CopilotChatCommit<cr>",
        mode = "n",
        desc = "🧩 Redactar el mensaje de commit (cambios preparados en Git)",
      },

      -- Utilidades de texto
      -- z, igual que <leader>az en CodeCompanion. Con texto seleccionado dentro del chat de
      -- Copilot, el resumen se pide en ese mismo chat.
      {
        "<leader>kz",
        function()
          if vim.fn.mode():match("^[vV\22]") and vim.bo.filetype == "copilot-chat" then
            local lineas = require("config.ia_resumir").seleccion()
            vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
            return require("config.ia_resumir").en_chat_copilot(lineas)
          end
          chat_cmd("Resumir")()
        end,
        mode = { "n", "v" },
        desc = "📝 Resumir y explicar en sencillo (selección, archivo o texto del chat)",
      },
      -- g de «gramática»: la s es «enviar a Claude» en <leader>a
      { "<leader>kg", chat_cmd("Spelling"), mode = { "n", "v" }, desc = "✍️ Corregir ortografía y gramática" },
      { "<leader>kW", chat_cmd("Wording"), mode = { "n", "v" }, desc = "✍️ Mejorar la redacción" },
      -- B de «breve»: la C es «comentar» en <leader>a
      { "<leader>kB", chat_cmd("Concise"), mode = { "n", "v" }, desc = "✍️ Hacer el texto más breve" },
    },

    opts = {
      -- ── Identidad / contenido ──────────────────────────────────────────────
      system_prompt = system_prompt,
      prompts = prompts,

      -- ── Modelo y comportamiento del LLM ────────────────────────────────────
      model = "auto", -- Cambiá con :CopilotChatModels
      temperature = 0.1, -- 0-2, creatividad
      language = "Spanish", -- Idioma de respuesta
      sticky = nil, -- Mensajes "sticky" persistentes (string|table)
      tools = nil, -- Tools habilitadas (nil = todas)
      trusted_tools = nil, -- 'copilot' | { 'file', 'grep' } | true
      headless = false, -- Modo no-interactivo (sin UI)
      callback = nil, -- Función llamada con cada respuesta

      -- ── UX / UI ────────────────────────────────────────────────────────────
      auto_insert_mode = true, -- Entra en insert al abrir el chat
      insert_at_end = false, -- Inserta cursor al final del buffer
      clear_chat_on_new_prompt = false, -- Limpia historial al enviar nuevo prompt
      auto_follow_cursor = true, -- Auto-scroll al final
      auto_fold = false, -- Plega automáticamente respuestas
      show_folds = true, -- Muestra folds visualmente
      show_help = true, -- Hint de ayuda en el chat
      highlight_selection = true, -- Resalta la selección incluida
      highlight_headers = true, -- Resalta headers User/Copilot
      remember_as_sticky = true, -- Recuerda config como sticky
      stop_on_function_failure = false, -- Detiene si falla una tool

      -- ── Headers / separadores ──────────────────────────────────────────────
      headers = {
        user = "  Tú",
        assistant = "  Copilot ",
        tool = "  Tool",
      },
      separator = "───",

      -- ── Ventana del chat ───────────────────────────────────────────────────
      window = {
        -- Flotante, centrada y con bordes redondeados, como el chat de CodeCompanion
        layout = "float", -- 'vertical' | 'horizontal' | 'float' | 'replace'
        width = 0.85, -- % del editor
        height = 0.85, -- % del editor
        relative = "editor", -- 'editor' | 'win' | 'cursor' | 'mouse'
        border = "rounded", -- 'none'|'single'|'double'|'rounded'|'solid'|'shadow'
        row = nil, -- nil: centrada
        col = nil, -- nil: centrada
        title = " Copilot Chat ",
        -- Sobre una respuesta con código, Ctrl+Enter o Ctrl+y la lleva al archivo para revisarla
        footer = " Ctrl+Enter enviar · Ctrl+y revisar el código en el archivo · gh teclas ",
        zindex = 40, -- encima del código, debajo de avisos y menús
        blend = 0, -- Transparencia 0-100
      },

      -- ── Persistencia / paths ───────────────────────────────────────────────
      log_path = vim.fn.stdpath("state") .. "/CopilotChat.log",
      history_path = vim.fn.stdpath("data") .. "/copilotchat_history",
      log_level = "info", -- 'trace'|'debug'|'info'|'warn'|'error'|'off'
      debug = false,
      proxy = nil, -- "https://user:pass@host:port"
      allow_insecure = false, -- TLS sin verificar
      chat_autocomplete = true, -- Completado dentro del buffer del chat
      instruction_files = { ".github/copilot-instructions.md", "AGENTS.md" },

      -- ── Mappings dentro de la ventana del chat ─────────────────────────────
      mappings = {
        complete = { insert = "<Tab>" },
        close = { normal = "q", insert = "<C-c>" },
        reset = { normal = "<C-l>", insert = "<C-l>" },
        -- Ctrl+Enter: con el cursor en una respuesta con código, la acepta (solo dentro de
        -- la selección); en tu mensaje, lo envía. Enter hace nueva línea.
        submit_prompt = {
          normal = "<C-CR>",
          insert = "<C-CR>",
          callback = function(source)
            local chat = require("CopilotChat").chat
            if chat and chat:visible() and vim.fn.mode() == "n" then
              if bloque_bajo_cursor(chat) or (mensaje_vacio(chat) and ultimo_bloque(chat)) then
                return aceptar_con_cuidado(source)
              end
            end
            return require("CopilotChat.config.mappings").submit_prompt.callback(source)
          end,
        },
        toggle_sticky = { normal = "grr" },
        clear_stickies = { normal = "grx" },
        accept_diff = { normal = "<C-y>", insert = "<C-y>", callback = aceptar_con_cuidado },
        jump_to_diff = { normal = "gj" },
        quickfix_answers = { normal = "gqa" },
        quickfix_diffs = { normal = "gqd" },
        yank_diff = { normal = "gy", register = '"' },
        show_diff = { normal = "gd", full_diff = false },
        show_info = { normal = "gi" },
        show_context = { normal = "gc" },
        show_help = { normal = "gh" },
      },
    },

    config = function(_, opts)
      local chat = require("CopilotChat")

      vim.api.nvim_create_autocmd("BufEnter", {
        pattern = "copilot-chat",
        callback = function()
          vim.opt_local.relativenumber = true
          vim.opt_local.number = false
        end,
      })

      -- Ctrl+y con texto seleccionado en el chat: lo inserta en el archivo, debajo del cursor
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "copilot-chat",
        callback = function(ev)
          vim.keymap.set("x", "<C-y>", function()
            local lineas = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
            vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
            insertar_en_origen(lineas, require("CopilotChat").chat:get_source())
          end, { buffer = ev.buf, desc = "Insertar lo seleccionado en el archivo, debajo del cursor" })
        end,
      })

      -- /Ayuda: preguntar cómo se usa la IA, con la misma guía que /ayuda de CodeCompanion
      -- (prompts/comun.lua). Se agrega antes de setup, que crea los comandos de cada instrucción.
      local ayuda = require("config.ia").comun().ayuda
      if ayuda then
        opts.prompts.Ayuda = { description = "❓ Preguntar cómo usar la IA (teclas, instrucciones, costos)", prompt = ayuda() }
      end
      chat.setup(opts)
      -- Quitar de <leader>kp las instrucciones del complemento que repiten las propias (Fix ≈ FixCode, Docs ≈ Documentation)
      local cfg = require("CopilotChat.config")
      cfg.prompts.Fix, cfg.prompts.Docs = nil, nil
    end,
  },

  -- Blink integration: desactiva el provider 'path' dentro del buffer del chat
  -- porque '/' pisa los comandos de CopilotChat (/Explain, /Review, etc.).
  {
    "saghen/blink.cmp",
    optional = true,
    ---@module 'blink.cmp'
    ---@type blink.cmp.Config
    opts = {
      sources = {
        providers = {
          path = {
            enabled = function()
              return vim.bo.filetype ~= "copilot-chat"
            end,
          },
        },
      },
    },
  },
}
