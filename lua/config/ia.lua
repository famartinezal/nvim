-- Ayudas en español para CodeCompanion: clave de API, diagnóstico, guía rápida y avisos.
--
-- Comandos (existen desde el arranque, aunque CodeCompanion aún no esté cargado):
--   :IAClave   guarda la clave de API de Anthropic (se escribe oculta)
--   :IAEstado  revisa clave, conexión y últimos errores
--   :IAAyuda   guía rápida: cómo usar el chat, la edición en línea y el diff
--   :IASaldo   lo gastado y lo que queda (está en config/ia_gasto.lua)
--
-- La clave se guarda en un archivo fuera del repositorio. Nunca se escribe en el código
-- ni en ANTHROPIC_API_KEY: esa variable haría que Claude Code cobre por la API en vez de
-- usar el plan Max.

local M = {}

M.archivo_clave = vim.fs.joinpath(vim.fn.stdpath("data"), "codecompanion", "anthropic_key")
M.modelo = "claude-sonnet-5-6"
-- El modelo elegido con <leader>am se recuerda entre sesiones
M.archivo_modelo = vim.fs.joinpath(vim.fn.stdpath("data"), "codecompanion", "modelo")
do
  local f = io.open(M.archivo_modelo, "r")
  if f then
    local guardado = vim.trim(f:read("*a") or "")
    f:close()
    if guardado:match("^claude%-") then
      M.modelo = guardado
    end
  end
end
-- Modelos que se muestran mientras llega la lista completa de Anthropic: los vigentes en
-- diciembre de 2026 (https://platform.claude.com/docs/en/models/overview). Por millón de
-- tokens, entrada / salida: Sonnet 2 / 10 US$ · Opus 4 / 20 · Haiku 0,10 / 0,50
M.modelos_basicos = {
  ["claude-sonnet-5-6"] = { formatted_name = "Claude Sonnet 5.6" },
  ["claude-opus-5-6"] = { formatted_name = "Claude Opus 5.6" },
  ["claude-haiku-5-5"] = { formatted_name = "Claude Haiku 5.5" },
  -- El más capaz, pero 4 veces el precio de Sonnet (8 / 40 US$ por millón de tokens)
  ["claude-fable-5-2"] = { formatted_name = "Claude Fable 5.2" },
}
M.registro = vim.fs.joinpath(vim.fn.stdpath("data"), "codecompanion.log")

local function avisar(msg, nivel, extra)
  vim.notify(msg, nivel or vim.log.levels.INFO, vim.tbl_extend("force", { title = "IA" }, extra or {}))
end

-- <leader>am: elegir el modelo de CodeCompanion. Vale para los chats abiertos, la edición
-- en línea (<leader>ae) y las instrucciones (<leader>ax, af…), y queda guardado.
function M.elegir_modelo()
  local modelos = M.modelos_basicos
  local ok, adaptador = pcall(function() return require("codecompanion.adapters").resolve("anthropic") end)
  local opciones = ok and adaptador and adaptador.schema.model.choices
  if type(opciones) == "function" then
    local bien, lista = pcall(opciones, adaptador)
    if bien and type(lista) == "table" and next(lista) then modelos = lista end
  elseif type(opciones) == "table" and next(opciones) then
    modelos = opciones
  end
  local items = {}
  for clave, datos in pairs(modelos) do
    local id = type(clave) == "number" and datos or clave
    local nombre = type(datos) == "table" and datos.formatted_name or id
    items[#items + 1] = { id = id, nombre = nombre }
  end
  table.sort(items, function(a, b) return a.id < b.id end)
  vim.ui.select(items, {
    prompt = "Modelo de IA (ahora: " .. M.modelo .. ")",
    format_item = function(it)
      return (it.id == M.modelo and "✓ " or "  ") .. it.nombre .. (it.nombre ~= it.id and ("  · " .. it.id) or "")
    end,
  }, function(it)
    if not it then return end
    M.modelo = it.id
    vim.fn.mkdir(vim.fs.dirname(M.archivo_modelo), "p")
    local f = io.open(M.archivo_modelo, "w")
    if f then f:write(it.id) f:close() end
    local cambiados = 0
    local bien, chats = pcall(function() return require("codecompanion").buf_get_chat() end)
    for _, entrada in ipairs(bien and chats or {}) do
      local chat = entrada.chat
      if chat and chat.adapter and chat.adapter.name == "anthropic" and pcall(chat.change_model, chat, { model = it.id }) then
        cambiados = cambiados + 1
      end
    end
    avisar(("Modelo: %s%s"):format(it.nombre, cambiados > 0 and (" (también en " .. cambiados .. " chat abierto)") or ""))
  end)
end

function M.hay_clave()
  return vim.fn.filereadable(M.archivo_clave) == 1 and vim.fn.getfsize(M.archivo_clave) > 0
end

--- Adaptador por defecto: siempre la API de Anthropic. Decisión (2026-12-09): no se usa el
--- puente ACP de Claude Code; usar el plan Max desde herramientas de terceros arriesga la
--- cuenta. Claude Code se sigue usando en la terminal.
function M.adaptador_por_defecto()
  return "anthropic"
end

--- ¿Se puede usar este adaptador? Si es la API de Anthropic y falta la clave, explica qué
--- hacer y devuelve false (así no se manda una petición que fallará).
function M.listo(adaptador)
  adaptador = adaptador or M.adaptador_por_defecto()
  if adaptador == "anthropic" and not M.hay_clave() then
    avisar("Falta la clave de API de Anthropic: ejecuta :IAClave.", vim.log.levels.ERROR)
    return false
  end
  return true
end

local aviso_falta_clave = false
--- Lee la clave para el adaptador. Si falta, explica cómo crearla (una vez por sesión).
function M.leer_clave()
  local f = io.open(M.archivo_clave, "r")
  if not f then
    if not aviso_falta_clave then
      aviso_falta_clave = true
      vim.schedule(function()
        avisar("Falta la clave de API de Anthropic.\nEjecuta :IAClave para guardarla, o :IAEstado para revisar.", vim.log.levels.ERROR)
      end)
    end
    return nil
  end
  local clave = vim.trim(f:read("*a") or "")
  f:close()
  return clave ~= "" and clave or nil
end

function M.guardar_clave()
  local clave = vim.trim(vim.fn.inputsecret("Pega tu clave de API de Anthropic (no se muestra): "))
  if clave == "" then
    return avisar("Cancelado: no se guardó nada.", vim.log.levels.WARN)
  end
  if not clave:match("^sk%-ant%-") then
    local r = vim.fn.confirm("La clave no empieza por «sk-ant-». ¿Guardarla de todos modos?", "&Sí\n&No", 2)
    if r ~= 1 then
      return avisar("Cancelado: no se guardó nada.", vim.log.levels.WARN)
    end
  end
  vim.fn.mkdir(vim.fs.dirname(M.archivo_clave), "p")
  local f, err = io.open(M.archivo_clave, "wb")
  if not f then
    return avisar("No se pudo guardar la clave: " .. tostring(err), vim.log.levels.ERROR)
  end
  f:write(clave)
  f:close()
  aviso_falta_clave = false
  avisar("Clave guardada fuera del repositorio. Probando la conexión…")
  M.probar_conexion(function(ok, detalle)
    avisar(ok and ("✓ Conexión con Anthropic correcta (" .. detalle .. ").") or ("✗ " .. detalle), ok and vim.log.levels.INFO or vim.log.levels.ERROR)
  end)
end

--- Pide la lista de modelos (no cuesta nada). La clave va por la entrada estándar de curl,
--- así no aparece en la lista de procesos.
function M.probar_conexion(cb)
  local clave = M.hay_clave() and M.leer_clave()
  if not clave then
    return cb(false, "No hay clave guardada (usa :IAClave).")
  end
  vim.system({
    "curl", "-s", "-o", "-", "-w", "\n%{http_code}", "--max-time", "15",
    "-H", "@-", "-H", "anthropic-version: 2023-06-01",
    "https://api.anthropic.com/v1/models?limit=100",
  }, { stdin = "x-api-key: " .. clave .. "\n", text = true }, function(r)
    vim.schedule(function()
      local cuerpo, codigo = (r.stdout or ""):match("^(.*)\n(%d+)%s*$")
      if r.code ~= 0 or not codigo then
        return cb(false, "Sin respuesta de api.anthropic.com (¿red o proxy?).")
      end
      if codigo == "200" then
        local ok, datos = pcall(vim.json.decode, cuerpo)
        local n = ok and datos.data and #datos.data or 0
        return cb(true, n .. " modelos disponibles")
      elseif codigo == "401" then
        return cb(false, "La clave no es válida (error 401). Vuelve a guardarla con :IAClave.")
      end
      cb(false, "Anthropic respondió con el código " .. codigo .. ".")
    end)
  end)
end

local function ultimos_errores(n)
  local f = io.open(M.registro, "r")
  if not f then
    return {}
  end
  local lineas = {}
  for l in f:lines() do
    lineas[#lineas + 1] = l
  end
  f:close()
  local errores = {}
  for i = #lineas, 1, -1 do
    if lineas[i]:match("^%[ERROR%]") and lineas[i + 1] then
      table.insert(errores, 1, lineas[i]:gsub("%[ERROR%] ", "") .. " · " .. lineas[i + 1]:sub(1, 140))
      if #errores >= n then
        break
      end
    end
  end
  return errores
end

--- Ventana flotante con texto Markdown; q o <Esc> la cierran.
--- Opciones de snacks para menús largos de vim.ui.select: casi todo el alto de la pantalla
--- (antes se veían 9 de 29 opciones) y un panel abajo con la descripción completa de la
--- opción marcada, partida en líneas (en la lista, las descripciones largas se cortan).
--- `detalle(item)` devuelve el texto completo de cada opción.
function M.select_largo(detalle)
  return {
    layout = {
      preset = "select", hidden = {}, layout = { height = 0.9 },
      -- Alto de la lista en filas enteras: el cálculo de snacks da decimales (13,2) cuando
      -- se muestra el panel de detalle, y Neovim lo rechaza («Number is not integral»)
      config = function(l)
        for _, caja in ipairs(l.layout) do
          if caja.win == "list" then caja.height = math.max(4, math.floor(vim.o.lines * 0.5)) end
        end
      end,
    },
    preview = function(ctx)
      ctx.preview:reset()
      ctx.preview:set_lines(vim.split(detalle(ctx.item.item or ctx.item) or "", "\n"))
      ctx.preview:set_title("Detalle")
    end,
    win = { preview = { wo = { wrap = true, linebreak = true, number = false, signcolumn = "no" } } },
  }
end

function M.flotante(titulo, lineas)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lineas)
  vim.bo[buf].filetype = "markdown"
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  local ancho = math.min(90, vim.o.columns - 4)
  -- Alto con las líneas largas ya partidas (antes contaba líneas y el final quedaba fuera)
  local filas = 0
  for _, l in ipairs(lineas) do
    filas = filas + math.max(1, math.ceil(vim.fn.strdisplaywidth(l) / ancho))
  end
  local alto = math.min(filas, vim.o.lines - 6)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor", width = ancho, height = alto,
    row = math.floor((vim.o.lines - alto) / 2) - 1, col = math.floor((vim.o.columns - ancho) / 2),
    border = "rounded", title = " " .. titulo .. " ", title_pos = "center",
    footer = " q: cerrar ", footer_pos = "right",
  })
  vim.wo[win].wrap = true
  vim.wo[win].linebreak = true
  vim.wo[win].conceallevel = 2
  -- Con ajuste por palabras hacen falta más filas que la cuenta de arriba: se mide de verdad
  local reales = math.min(vim.api.nvim_win_text_height(win, {}).all, vim.o.lines - 6)
  if reales ~= alto then
    vim.api.nvim_win_set_config(win, { relative = "editor", height = reales,
      row = math.floor((vim.o.lines - reales) / 2) - 1, col = math.floor((vim.o.columns - ancho) / 2) })
  end
  for _, k in ipairs({ "q", "<Esc>" }) do
    vim.keymap.set("n", k, "<Cmd>close<CR>", { buffer = buf, nowait = true })
  end
end

function M.estado()
  local l = { "# Estado de la IA en Neovim", "" }
  local function fila(ok, texto)
    l[#l + 1] = (ok and "- ✓ " or "- ✗ ") .. texto
  end
  fila(M.hay_clave(), "Clave de API de Anthropic: " .. (M.hay_clave() and "guardada" or "**falta** → `:IAClave`"))
  fila(true, "Conexión con Anthropic: _probando…_")
  local fila_conexion = #l
  fila(not vim.env.ANTHROPIC_API_KEY, "Variable ANTHROPIC_API_KEY: " .. (vim.env.ANTHROPIC_API_KEY
    and "**definida**: Claude Code cobrará por la API. Bórrala." or "no definida (bien)"))
  fila(true, ("Adaptador por defecto: `%s`, modelo `%s`"):format(M.adaptador_por_defecto(), M.modelo))
  local bien, gasto = pcall(function() return require("config.ia_gasto").resumen() end)
  if bien then
    fila(true, gasto)
  end
  l[#l + 1] = ""
  l[#l + 1] = "## Últimos errores del registro"
  local errs = ultimos_errores(4)
  if #errs == 0 then
    l[#l + 1] = "_Ninguno._"
  end
  for _, e in ipairs(errs) do
    l[#l + 1] = "- " .. e
  end
  l[#l + 1] = ""
  l[#l + 1] = "Registro completo: `" .. M.registro .. "`"
  M.flotante("IA: estado", l)
  local buf = vim.api.nvim_get_current_buf()
  M.probar_conexion(function(ok, detalle)
    if vim.api.nvim_buf_is_valid(buf) then
      vim.bo[buf].modifiable = true
      vim.api.nvim_buf_set_lines(buf, fila_conexion - 1, fila_conexion, false,
        { (ok and "- ✓ " or "- ✗ ") .. "Conexión con Anthropic: " .. detalle })
      vim.bo[buf].modifiable = false
    end
  end)
end

M.guia = {
  "# Guía rápida de IA (CodeCompanion)",
  "",
  "## Primeros pasos",
  "1. `:IAClave` o `<leader>ak` guarda tu clave de API de Anthropic (una sola vez).",
  "2. `:IAEstado` o `<leader>aE` comprueba que todo funcione.",
  "",
  "## Dónde encontrar esta ayuda",
  "- Menú `<leader>a` (which-key): `<leader>ah` guía, `<leader>aE` estado, `<leader>ak` clave.",
  "- Menú de acciones `<leader>ap`: primera opción «📖 Ayuda de la IA (español)».",
  "- Dentro del chat: `gh` guía, `gH` estado, `?` todos los atajos.",
  "- Moverte en el chat: `}` / `{` párrafo siguiente o anterior, `]]` / `[[` mensaje, `g}` / `g{` otro chat abierto.",
  "- **Pregúntale a la IA:** en el chat, `/ayuda` y tu duda (en Copilot, `/Ayuda`).",
  "- En un diff de la IA: `?` muestra las teclas.",
  "",
  "## Las tres formas de usarla",
  "| Atajo | Qué hace |",
  "|---|---|",
  "| `<leader>aq` | **Chat** al lado del código. En visual: envía la selección al chat |",
  "| `<leader>ae` | **Editar en línea**: describe el cambio y la IA modifica el archivo |",
  "| `<leader>ap` | **Menú de acciones**: tus instrucciones (también las científicas) y las de fábrica |",
  "| `<leader>ao` | **Opciones del chat**: todos los `/` `#` `@` explicados; eliges y se aplican |",
  "| `<leader>am` | **Cambiar el modelo** (Sonnet, Opus, Haiku…): vale para todo y se recuerda |",
  "",
  "En la caja de «Editar con IA»: `Ctrl+Enter` envía, `Esc` y luego `q` cierra, `ga` (modo normal) cambia de",
  "modelo. Sin selección, la IA puede cambiar todo el archivo.",
  "",
  "**Seguir el hilo:** si preguntas, responde en una ventana flotante. Pulsa `i` (o `r`, `a`, `o`, `Enter`) para",
  "responderle: se abre la caja en «Seguir la conversación». También puedes abrir la caja",
  "(`<leader>ae`) y pulsar `↑`. `↓` vuelve a una conversación nueva. Para conversaciones",
  "largas, mejor el chat (`<leader>aq`).",
  "",
  "## Pasar el código del chat a tu archivo (sin guardar)",
  "En modo normal, pon el cursor en el bloque de código de la respuesta (o en cualquier parte: usa el último).",
  "Encima del código verás qué va a pasar. Son las mismas teclas en CodeCompanion y en Copilot.",
  "| Tecla | Qué hace |",
  "|---|---|",
  "| `Ctrl+y` (en el chat) | Lleva el bloque al archivo y abre la **revisión parte por parte**: `Ctrl+y` acepta un bloque, `Ctrl+x` lo rechaza, `Ctrl+Enter` acepta todo, `Esc` nada. Si enviaste una selección, cambia solo esas líneas. Si no, y el código ya está en tu archivo (p. ej. pediste comentarlo), lo actualiza en su sitio sin duplicarlo; si es nuevo, lo inserta debajo del cursor |",
  "| `Ctrl+Enter` (en el chat) | Hace lo mismo sobre un bloque de la IA o con tu mensaje vacío. Si escribiste algo, lo envía |",
  "| `Ctrl+y` (en visual, en el chat) | Lleva solo las líneas seleccionadas del chat, debajo del cursor del archivo |",
  "| `gy` (en el chat) | Solo copia el bloque al portapapeles |",
  "| `gp` / `gP` (solo CodeCompanion) | `gp` es igual a `Ctrl+y`; `gP` inserta siempre debajo del cursor, sin tocar la selección |",
  "| `<leader>ay` (en el archivo) | Trae el último código de CodeCompanion debajo del cursor, sin abrir el chat, y lo revisas |",
  "| `<leader>ay` (en visual) | Revisa parte por parte el reemplazo de lo seleccionado por el último código del chat |",
  "**Si pediste una revisión o sugerencias:** `Ctrl+Enter` en el chat las lleva todas a tu texto y decides una por una,",
  "sin volver al chat: `}` siguiente, `Ctrl+y` acepta, `Ctrl+x` rechaza, `Esc` termina. `Ctrl+y` en el chat lleva solo la",
  "del cursor; ya en el texto, `Ctrl+Enter` muestra las demás.",
  "**Si tu archivo es Markdown o Quarto:** `Ctrl+y` lleva la respuesta completa, con texto y código. Con el cursor sobre un",
  "bloque lleva solo ese, con sus marcas (en Quarto, `{r}`, que se ejecuta al generar el documento). Si es una corrección de",
  "algo que ya está en la nota, lo actualiza en su sitio; si no, lo pone después del párrafo del cursor.",
  "Nada queda escrito hasta que lo aceptes. Después el archivo queda modificado, no guardado: `u` deshace, `:w` guarda.",
  "**Comentar un archivo, sobre todo si es largo:** no uses el chat; en el archivo pulsa `<leader>aC` (o `:IAComentar`).",
  "Lo envía por partes y la IA devuelve solo los comentarios, así que no se corta ni cambia tu código. Eliges:",
  "breves y claros (Enter), para aprender, o con una indicación tuya. Puedes seguir trabajando; `:IAComentar!` cancela.",
  "**Dar formato:** `<leader>cf`, o al guardar (R, Python, SQL de PostgreSQL y DuckDB…). No usa IA. En Quarto, `<leader>cF`.",
  "**Ir agregando varios bloques:** acepta uno, vuelve al chat (`<leader>aq` o `<leader>kq`), pon el cursor en el",
  "siguiente y `Ctrl+y`. Entra a continuación del anterior.",
  "",
  "## Enviar una imagen al chat",
  "- Captura de pantalla (`Win+Shift+S`): en el chat, `<leader>ii`. Escribe un enlace `[Imagen](<ruta>)` y,",
  "  al enviar, Claude recibe la imagen. Si ves solo una ruta suelta, no es un enlace y no la verá.",
  "- Archivo en disco: `<leader>ao` → `/file`, o escribe `[Nombre](C:/ruta/imagen.png)` en tu mensaje.",
  "",
  "## Instrucciones rápidas",
  "Con selección actúan sobre ella; las marcadas con «archivo» también funcionan sin selección.",
  "| Atajo | Acción |",
  "|---|---|",
  "| `<leader>ax` | Explicar código paso a paso, o resumir una nota o texto (selección o archivo) |",
  "| `<leader>az` | **Resumir y explicar en sencillo**, breve (selección o archivo). Seleccionando texto **dentro del chat** (p. ej. una respuesta larga), lo pide en ese mismo chat. En el chat también: `/resumir` |",
  "| `<leader>af` | Corregir errores (solo selección; te muestra el diff) |",
  "| `<leader>aC` | Comentar por partes, aunque el archivo sea largo: explica el porqué y no toca el código (selección o archivo) |",
  "| `<leader>aD` | Documentar funciones con docstrings NumPy, roxygen2… (solo selección) |",
  "| `<leader>ar` | Revisar: errores, rendimiento y datos geográficos (selección o archivo) |",
  "| `<leader>at` | Escribir pruebas: pytest, testthat (solo selección) |",
  "| `<leader>aL` | Explicar los diagnósticos del LSP (selección o archivo) |",
  "| `<leader>aM` | Mensaje de commit (con lo preparado en git) |",
  "",
  "**Copilot usa las mismas letras con `<leader>k`** (incluido en la suscripción, sin pago",
  "por uso): `kq` chat, `ke` editar o generar, `kx` explicar, `kr` revisar, `kf` corregir,",
  "`kt` pruebas, `kD` documentar, `kL` errores, `kM` commit, `kp` instrucciones, `km` modelo,",
  "`kz` resumir y explicar en sencillo (también con texto seleccionado en su chat, o `/Resumir`).",
  "",
  "En el menú de acciones también están «Optimizar» y «Traducir comentarios al español».",
  "",
  "## Instrucciones científicas (escríbelas en el chat o búscalas en `<leader>ap`)",
  "Envían la selección o, si no hay, el archivo completo.",
  "| Comando | Para qué | Ejemplo |",
  "|---|---|---|",
  "| `/geo_review` | CRS, NoData, alineación, áreas | ¿Este cálculo de área de lotes usa la proyección correcta? |",
  "| `/science_review` | Método, muestra, validación; termina en PASS/FAIL | Revisa la validación de este clasificador de arroz |",
  "| `/postgis` | SQL espacial de solo lectura | Cruce de puntos ENAM con lotes usando ST_DWithin |",
  "| `/sar` | Sentinel-1 con SNAP: GRD, SLC, DpRVI | Revisa este grafo de gpt para calibrar y filtrar speckle |",
  "| `/fenologia` | Series de tiempo y fechas de siembra | ¿El suavizado corre la fecha de siembra del NDVI? |",
  "| `/quarto` | Informes reproducibles | Figuras, citas y freeze de un informe |",
  "| `/rust_geo` | Rust, solo tras medir | ¿Vale la pena pasar este bucle a Rust? |",
  "| `/enam_qc` | Calidad de encuestas | Coherencia entre área, producción y rendimiento |",
  "| `/colab` | Preparar un proceso para Colab | Qué subir, GPU o CPU, puntos de control |",
  "| `/economia` | Precios, costos, rendimientos | ¿Deflacté bien los precios con el IPC? |",
  "| `/codigo_muerto` | Funciones e importaciones sin uso | Limpiar un script viejo de PyQGIS |",
  "| `/reproducibilidad` | Entornos, semillas, datos | ¿Correrá igual en otra máquina? |",
  "",
  "## Revisar los cambios que propone (diff en línea)",
  "| Tecla | Acción |",
  "|---|---|",
  "| `}` / `{` | Cambio siguiente / anterior |",
  "| `Ctrl+y` / `Ctrl+x` | Aceptar / rechazar **solo el bloque del cursor** (revisar uno por uno) |",
  "| `Ctrl+Enter` / `Esc` | Aceptar / rechazar **todos** los cambios (con selección, solo dentro de ella) |",
  "| `u` | Deshacer la última decisión de bloque |",
  "| `?` | Ver todas las teclas |",
  "",
  "Esta misma revisión se abre en «Editar con IA» (`<leader>ae`) y al llevar al archivo el código de",
  "los dos chats con `Ctrl+y` (o `Ctrl+Enter` sobre el bloque), tengas o no una selección.",
  "`Ctrl+Enter` acepta y `Esc` descarta también en `<leader>ke` (Copilot) y en Claude Code.",
  "Si pediste el cambio con una selección,",
  "solo se aplica lo que cae dentro de ella; lo que la IA cambie fuera se ignora.",
  "",
  "**Revisar uno por uno:** `}` lleva al bloque siguiente; en cada uno, `Ctrl+y` lo acepta o",
  "`Ctrl+x` lo descarta. Al decidir el último, la revisión se cierra sola. La unidad es el",
  "bloque (líneas seguidas que cambian juntas), no la línea suelta.",
  "",
  "## Dentro del chat",
  "El chat se abre en una ventana flotante. `Ctrl+Enter` envía (en modo normal o insertar); `Enter` hace una nueva",
  "línea. Es la misma orden en CodeCompanion y en Copilot. En modo normal (`Esc` si estás escribiendo),",
  "`Ctrl+c` detiene la respuesta y `q` cierra el chat.",
  "`ga` cambia de modelo; `?` muestra todas las teclas. Al escribir `#`, `/` o `@` aparece",
  "un menú con lo disponible y su explicación. Si no las recuerdas: `<leader>ao`.",
  "",
  "### `#` Mostrarle algo a la IA (escríbelo dentro de tu pregunta)",
  "| Escribe | Qué envía | Ejemplo |",
  "|---|---|---|",
  "| `#{buffer}` | El archivo actual | ¿Por qué #{buffer} da NDVI mayor que 1? |",
  "| `#{buffers}` | Todos los archivos abiertos | ¿#{buffers} usan el mismo CRS? |",
  "| `#{diagnostics}` | Errores del LSP con el código | Explica #{diagnostics} |",
  "| `#{diff}` | Tus cambios de git sin confirmar | ¿#{diff} rompe algo? |",
  "| `#{terminal}` | Lo último que salió en la terminal | Corrí el script y falló: #{terminal} |",
  "| `#{viewport}` | Solo lo visible en pantalla (ahorra tokens) | ¿Qué hace #{viewport}? |",
  "| `#{messages}` | Mensajes de Neovim | Neovim mostró un error: #{messages} |",
  "",
  "### `/` Comandos (escríbelos solos, al inicio de una línea)",
  "| Comando | Qué hace | Cuándo usarlo |",
  "|---|---|---|",
  "| `/file`, `/buffer` | Agrega un archivo (del disco o abierto) | Darle tu .sql y tu .py a la vez |",
  "| `/symbols` | Solo funciones y clases de un archivo | Archivos grandes: ahorra tokens |",
  "| `/fetch` | Trae una página web | Documentación de un operador de SNAP o de GDAL |",
  "| `/skills` | Agrega una de tus skills | teledeteccion-arroz, investigacion-economica, modelos-geoai, auditoria-cientifica, colab |",
  "| `/rules` | Agrega reglas | «proyecto»: el CLAUDE.md de la carpeta (no va por defecto) |",
  "| `/compact` | Resume el chat largo | Cuando el chat creció y cada mensaje cuesta más |",
  "| `/save`, `/resume` | Guarda y retoma un chat | Seguir mañana con el mismo análisis |",
  "| `/fork` | Copia el chat en uno nuevo | Probar otra idea sin perder la actual |",
  "| `/rename`, `/now`, `/help` | Nombre del chat, fecha, ayuda de Neovim | |",
  "| `/mcp` | Servidores MCP | Aún no hay ninguno configurado en CodeCompanion |",
  "| `/share` | ⚠️ Publica el chat en un Gist de GitHub | Sube a internet: nunca con datos institucionales |",
  "",
  "### `@` Dejar que la IA actúe",
  "- `@{files}`: lee y edita archivos por ti (verás los cambios para aceptarlos).",
  "- `@{agent}`: además ejecuta comandos (pide permiso antes de cada uno).",
  "",
  "## Chat de Copilot (`<leader>kq`)",
  "Incluido en la suscripción de Copilot (sin pago por uso). Se maneja casi igual que el de CodeCompanion:",
  "| Tecla | Qué hace |",
  "|---|---|",
  "| `Ctrl+Enter` | Envía tu mensaje. Con el cursor sobre una respuesta con código, la lleva al archivo para revisarla |",
  "| `Ctrl+y` (sobre una respuesta) | Lleva el código al archivo y abre la **revisión parte por parte** (con selección, solo esas líneas) |",
  "| `Ctrl+y` (en visual, en el chat) | Lleva lo seleccionado debajo del cursor del archivo, con revisión |",
  "| `gy` / `gd` | Copia el código de la respuesta / muestra el cambio |",
  "| `gh` | Todas las teclas del chat de Copilot |",
  "| `q` / `Ctrl+l` | Cierra el chat / empieza uno nuevo |",
  "| `<leader>kS` / `<leader>km` | Detiene la respuesta / cambia el modelo |",
  "| `/Nombre` | Instrucciones: `/Explain`, `/Resumir`, `/GeoReview`, `/SAR`, `/Fenologia`… (lista: `<leader>kp`) |",
  "",
  "## Preguntar cómo se usa",
  "En cualquiera de los dos chats escribe `/ayuda` (CodeCompanion) o `/Ayuda` (Copilot) y tu pregunta;",
  "responde con base en esta guía. Ej.: `/ayuda ¿cómo acepto solo una parte del cambio?` y `Ctrl+Enter`.",
  "En CodeCompanion, al escribir `/ayu` sale el menú: `Enter` (o `Ctrl+y`) lo elige y queda «❓ Mi duda:»",
  "para que escribas; `Tab` solo pasa a la opción siguiente. Escribirlo completo también funciona.",
  "También en los menús: «❓ Preguntar cómo usar la IA» en `<leader>ap` y en `<leader>kp`.",
  "",
  "## Costos",
  "Con la API, cada mensaje cuesta según los tokens. Al final de cada respuesta ves los tokens, lo que costó,",
  "lo gastado en el mes y lo que te queda: `(1313 tokens · US$0,004 · mes US$1,23 · quedan ≈US$98,77)`.",
  "- `:IASaldo` o `<leader>a$`: detalle del gasto (mes, sesión, por modelo).",
  "- `:IASaldo 87.40`: anota el saldo que ves en la consola (la API no lo informa). Desde ahí se le resta",
  "  lo que gastes en Neovim; anótalo de nuevo cada semana o cuando lleguen los créditos del mes.",
  "El límite de 200 USD que pusiste en la consola de Anthropic protege tu gasto.",
}

function M.ayuda()
  M.flotante("IA: guía rápida", M.guia)
end

--- Textos comunes de las instrucciones (prompts/comun.lua), para usarlos también en Copilot.
function M.comun()
  local ok, comun = pcall(dofile, vim.fs.joinpath(vim.fn.stdpath("config"), "prompts", "comun.lua"))
  return ok and comun or {}
end

--- Avisos de progreso: «Pensando…» mientras responde y qué hacer al terminar.
function M.avisos()
  local g = vim.api.nvim_create_augroup("ia_avisos", { clear = true })
  local function au(patron, fn)
    vim.api.nvim_create_autocmd("User", { group = g, pattern = patron, callback = fn })
  end
  -- En cada chat nuevo: no enviar a la API de Anthropic si falta la clave.
  au("CodeCompanionChatCreated", function(ev)
    local ok, chat = pcall(function() return require("codecompanion").buf_get_chat(ev.data.bufnr) end)
    if ok and chat then
      chat:add_callback("on_before_submit", function(_, datos)
        local nombre = datos and datos.adapter and datos.adapter.name
        if nombre == "anthropic" and not M.listo("anthropic") then
          return false
        end
      end)
    end
  end)
  au("CodeCompanionRequestStarted", function()
    avisar("🤖 La IA está trabajando…", vim.log.levels.INFO, { id = "ia_progreso", timeout = false })
  end)
  au("CodeCompanionRequestFinished", function(ev)
    local d = ev.data or {}
    if d.status == "error" then
      avisar("✗ La petición falló. Revisa :IAEstado (¿clave o red?).", vim.log.levels.ERROR, { id = "ia_progreso", timeout = 5000 })
    else
      avisar("✓ Listo", vim.log.levels.INFO, { id = "ia_progreso", timeout = 1200 })
    end
  end)
  au("CodeCompanionInlineFinished", function()
    -- También se dispara cuando la IA solo responde con texto: en ese caso show_reply
    -- (más abajo) cambia este aviso por «Respuesta lista».
    -- ga / gr no existen aquí (ia_proteccion.lua): con LSP, ga abría el menú de gai/gao
    avisar("Revisa los cambios:\nCtrl+y aceptar bloque · Ctrl+x rechazar bloque · } siguiente\nCtrl+Enter aceptar todo · Esc rechazar todo · u deshacer · ? ayuda",
      vim.log.levels.INFO, { id = "ia_progreso", timeout = 8000 })
  end)
end

--- Ajusta las ventanas de la edición en línea para que se entiendan solas:
--- * Caja «Editar con IA»: centrada, ancha, con las teclas en el pie. Al enviarla vuelve a
---   modo normal (si no, el archivo quedaba en modo insertar mientras la IA responde).
--- * Respuesta flotante: en modo normal, con pie «q cerrar · y copiar».
--- Pie de ventana que quepa en el ancho: usa la versión larga si cabe y si no la corta.
--- Antes el pie era más ancho que la caja y se salía del borde.
local function pie(ancho, largo, corto)
  return (vim.fn.strdisplaywidth(largo) <= ancho - 2) and largo or corto
end

--- Alto de la caja «Editar con IA» según lo escrito (con ajuste de línea), entre 2 y 12 filas.
--- Antes quedaba fija en 2 filas y el texto largo se salía de la vista.
local function ajustar_alto(win, buf)
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  -- Filas reales en pantalla (cuenta el ajuste por palabras y el símbolo ↪ de continuación)
  local filas = vim.api.nvim_win_text_height(win, {}).all
  local alto = math.max(2, math.min(12, filas))
  if vim.api.nvim_win_get_height(win) ~= alto then
    pcall(vim.api.nvim_win_set_config, win, { height = alto })
  end
end

function M.ajustar_ui()
  local g = vim.api.nvim_create_augroup("ia_ventanas", { clear = true })

  -- Chat: al fondo de la pantalla y a todo lo ancho (CodeCompanion lo abre debajo de la
  -- ventana actual, que puede ser solo una columna).
  vim.api.nvim_create_autocmd("User", {
    group = g,
    pattern = "CodeCompanionChatOpened",
    callback = function(ev)
      local buf = ev.data and ev.data.bufnr
      local win = buf and vim.fn.bufwinid(buf) or -1
      if win == -1 or vim.api.nvim_win_get_config(win).relative ~= "" then
        return
      end
      vim.api.nvim_win_call(win, function()
        vim.cmd("wincmd J")
        vim.cmd("resize " .. math.floor(vim.o.lines * 0.35))
      end)
      vim.wo[win].winfixheight = true
    end,
  })

  vim.api.nvim_create_autocmd("WinEnter", {
    group = g,
    callback = function()
      vim.schedule(function()
        local win = vim.api.nvim_get_current_win()
        local buf = vim.api.nvim_win_get_buf(win)
        if vim.bo[buf].filetype ~= "codecompanion_input" then
          return
        end
        local cfg = vim.api.nvim_win_get_config(win)
        if cfg.relative == "" then
          return
        end
        local ancho = math.max(60, math.min(100, math.floor(vim.o.columns * 0.6)))
        vim.api.nvim_win_set_config(win, {
          relative = "editor", width = ancho, height = cfg.height,
          row = math.floor(vim.o.lines * 0.25), col = math.floor((vim.o.columns - ancho) / 2),
          footer = pie(ancho, " Ctrl+Enter enviar · Esc q cerrar · ↑ seguir la conversación · ↓ nueva · ga modelo ",
            " Ctrl+Enter enviar · Esc q cerrar · ↑ seguir "),
          footer_pos = "center",
        })
        ajustar_alto(win, buf)
        if not vim.b[buf].ia_configurado then
          vim.b[buf].ia_configurado = true
          -- Al salir de la caja (enviar o cerrar), siempre a modo normal
          vim.api.nvim_create_autocmd("WinLeave", { buffer = buf, callback = function() vim.cmd.stopinsert() end })
          -- La caja crece mientras escribes
          vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
            buffer = buf,
            callback = function() ajustar_alto(vim.fn.bufwinid(buf), buf) end,
          })
        end
        vim.cmd.startinsert({ bang = true })
      end)
    end,
  })

  local ok, ui = pcall(require, "codecompanion.interactions.inline.ui")
  if ok and type(ui.show_reply) == "function" and not ui._ia_original then
    ui._ia_original = ui.show_reply
    ui.show_reply = function(o)
      vim.cmd.stopinsert()
      ui._ia_original(o)
      vim.schedule(function()
        local win = vim.api.nvim_get_current_win()
        local buf = vim.api.nvim_win_get_buf(win)
        if vim.api.nvim_win_get_config(win).relative == "" then
          return
        end
        vim.cmd.stopinsert()
        avisar("✓ Respuesta lista", vim.log.levels.INFO, { id = "ia_progreso", timeout = 1200 })
        -- Ancho para que quepa el pie; alto según las líneas ya partidas (antes la última
        -- palabra quedaba fuera de la vista)
        local largo = " i o r responder (sigue el hilo) · y copiar · Esc q cerrar "
        local corto = " i responder · y copiar · Esc q cerrar "
        local lineas = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
        local texto_max = 0
        for _, l in ipairs(lineas) do texto_max = math.max(texto_max, vim.fn.strdisplaywidth(l)) end
        local ancho = math.min(vim.o.columns - 4, math.max(vim.api.nvim_win_get_width(win),
          vim.fn.strdisplaywidth(largo) + 2, math.min(texto_max, 80)))
        vim.wo[win].wrap = true
        vim.wo[win].linebreak = true
        pcall(vim.api.nvim_win_set_config, win, { width = ancho })
        local filas = vim.api.nvim_win_text_height(win, {}).all
        local alto = math.max(1, math.min(filas, vim.o.lines - 6))
        local pos = vim.api.nvim_win_get_position(win)
        pcall(vim.api.nvim_win_set_config, win, {
          relative = "editor", width = ancho, height = alto,
          row = math.max(0, math.min(pos[1] - 1, vim.o.lines - alto - 4)),
          col = math.max(0, math.min(pos[2] - 1, vim.o.columns - ancho - 2)),
          title = " Respuesta de la IA ", title_pos = "center",
          footer = pie(ancho, largo, corto), footer_pos = "center",
        })
        -- q cierra (como en todos los chats). Esc no hace nada aquí: si cerrara, el q
        -- siguiente caería en el código y empezaría a grabar una macro.
        vim.keymap.set("n", "q", "<Cmd>close<CR>", { buffer = buf, nowait = true, desc = "Cerrar la respuesta" })
        vim.keymap.set("n", "<Esc>", "<Nop>", { buffer = buf, nowait = true })
        -- r: cerrar y abrir la caja ya en modo «seguir la conversación» (como pulsar ↑)
        local function responder()
          vim.cmd("close")
          vim.cmd("CodeCompanion")
          vim.defer_fn(function()
            if vim.bo.filetype == "codecompanion_input" then
              vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Up>", true, false, true), "m", false)
            end
          end, 80)
        end
        -- La respuesta es de solo lectura: cualquier tecla de escribir (i, a, o, Enter…)
        -- abre la caja para responder, en vez de dar «E21: 'modifiable' is off» (2026-12-12)
        for _, tecla in ipairs({ "r", "i", "a", "o", "I", "A", "O", "<CR>" }) do
          vim.keymap.set("n", tecla, responder, { buffer = buf, nowait = true, desc = "Responder (seguir la conversación)" })
        end
        vim.keymap.set("n", "y", function()
          vim.fn.setreg("+", table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n"))
          avisar("Respuesta copiada al portapapeles.")
        end, { buffer = buf, nowait = true, desc = "Copiar la respuesta" })
      end)
    end
  end
end

--- Traduce el título «Continue» de la caja cuando se sigue una conversación.
function M.traducir_titulos()
  local ok, input = pcall(require, "codecompanion.interactions.shared.input")
  if ok and type(input.set_title) == "function" and not input._ia_original then
    input._ia_original = input.set_title
    input.set_title = function(t)
      if type(t) == "string" then
        t = t:gsub("^ Continue · ", " ↩ Seguir la conversación · ")
      end
      return input._ia_original(t)
    end
  end
end

function M.comandos()
  vim.api.nvim_create_user_command("IAClave", M.guardar_clave, { desc = "Guardar la clave de API de Anthropic" })
  vim.api.nvim_create_user_command("IAEstado", M.estado, { desc = "Revisar el estado de la IA" })
  vim.api.nvim_create_user_command("IAAyuda", M.ayuda, { desc = "Guía rápida de la IA" })
end

return M
