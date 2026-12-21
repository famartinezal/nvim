-- CodeCompanion: chat de IA y edición en línea con diff revisable, todo en español.
--
-- Cómo empezar:  :IAClave (guarda la clave)  ·  :IAEstado (revisa)  ·  :IAAyuda (guía)
-- Las ayudas y avisos están en lua/config/ia.lua; las instrucciones propias, en prompts/.
--
-- Clave de API de Anthropic: se lee de un archivo fuera del repositorio
-- (%LOCALAPPDATA%\nvim-data\codecompanion\anthropic_key). No uses ANTHROPIC_API_KEY:
-- esa variable haría que Claude Code (plan Max) cobre por la API.
--
-- Adaptadores:
--   anthropic   → API de Anthropic, cobra por tokens (el único que se usa).
--   No se usa el puente ACP de Claude Code (decisión del 2026-12-09): usar el plan Max
--   desde herramientas de terceros arriesga la cuenta. Claude Code queda en la terminal.

local ia = require("config.ia")

-- Descripciones en español de atajos, comandos y contextos (se ven en la ayuda `?` del
-- chat y en el autocompletado). Solo claves que ya existen en codecompanion.
-- Los atajos van en 28 caracteres o menos: la ayuda alinea las teclas a la descripción más
-- larga y, con una de 55, cada línea se partía en dos en una pantalla de 89 columnas.
local descripciones = {
  ["interactions.chat.keymaps"] = {
    options = "Opciones y atajos", completion = "Menú de autocompletado",
    send = "Enviar (o revisar el código)", regenerate = "Repetir la última respuesta",
    close = "Cerrar el chat", stop = "Detener la respuesta",
    clear = "Borrar todo el chat", codeblock = "Insertar bloque de código",
    yank_code = "Copiar el último código", sync_all = "Contexto en vivo (sí/no)",
    sync_diff = "Solo cambios del contexto", next_chat = "Chat siguiente",
    previous_chat = "Chat anterior", next_header = "Encabezado siguiente",
    previous_header = "Encabezado anterior", change_adapter = "Cambiar adaptador y modelo",
    fold_code = "Plegar bloques de código", debug = "Depuración del chat",
    system_prompt = "Instrucciones de sistema", rules = "Quitar reglas del chat",
    clear_approvals = "Olvidar permisos dados",
    yolo_mode = "Modo de aprobar herramientas",
    goto_file_under_cursor = "Abrir archivo bajo cursor",
    copilot_stats = "Ver el uso de Copilot", tool_call_details = "Ver herramienta bajo cursor",
    scroll_chat_down = "Bajar media página", scroll_chat_up = "Subir media página",
    scroll_chat_jump = "Ir al final o al inicio",
    _btw = "Enviar un mensaje mientras responde",
  },
  ["interactions.inline.keymaps"] = { stop = "Detener la petición" },
  ["interactions.shared.keymaps"] = {
    view_diff = "Ver el cambio propuesto o la herramienta", always_accept = "Aceptar siempre en este archivo",
    accept_change = "Aceptar todos los cambios", reject_change = "Rechazar todos los cambios",
    cancel = "Cancelar las herramientas pendientes", accept_hunk = "Aceptar el bloque del cursor",
    reject_hunk = "Rechazar el bloque del cursor", undo_hunk = "Deshacer la última decisión de bloque",
    next_hunk = "Cambio siguiente", previous_hunk = "Cambio anterior", show_keymaps = "Ver estas teclas",
  },
  ["interactions.chat.slash_commands"] = {
    acp_session_options = "Opciones de la sesión del agente (modo, razonamiento)",
    -- Íconos: 📎 agregar archivos · 🌐 web · 💾 guardar chats · 🎓 skills · 🛠️ herramientas · 🗜️ ahorrar tokens
    buffer = "📎 Agregar un archivo abierto (eliges en una lista)",
    command = "Cambiar el comando que inicia el agente",
    compact = "🗜️ Resumir el chat largo para seguir gastando menos tokens",
    fetch = "🌐 Traer una página web (p. ej. documentación de GDAL, SNAP o PostGIS)",
    file = "📎 Agregar un archivo del disco (p. ej. un .sql o un .qmd)",
    ["file-from-url"] = "🌐 Agregar un archivo desde una URL (p. ej. un script de GitHub)",
    fork = "🔀 Copiar este chat en uno nuevo (probar otra idea sin perder esta)",
    help = "📖 Agregar una página de ayuda de Neovim",
    mcp = "🔌 Activar servidores MCP (aún no hay ninguno configurado)",
    ["mcp-prompts"] = "🔌 Insertar una instrucción de un servidor MCP",
    now = "🕒 Insertar la fecha y la hora",
    rename = "💾 Renombrar el chat guardado",
    resume = "💾 Retomar un chat guardado",
    rules = "📜 Agregar reglas: «proyecto» trae el CLAUDE.md de la carpeta",
    save = "💾 Guardar este chat para retomarlo después con /resume",
    skills = "🎓 Agregar una de tus skills (teledetección, economía, GeoAI, auditoría…)",
    ["skills-group"] = "🎓 Agregar un grupo de skills",
    symbols = "📎 Agregar solo funciones y clases de un archivo (ahorra tokens)",
    tools = "🛠️ Dar herramientas a la IA (leer y editar archivos, ejecutar comandos)",
    share = "⚠️ Publicar el chat en un Gist de GitHub (sube a internet; requiere token)",
  },
  ["interactions.shared.editor_context"] = {
    buffer = "📄 El archivo actual", buffers = "📄 Todos los archivos abiertos",
    code_review = "Tus comentarios de revisión pendientes",
    diagnostics = "⚠️ Errores y advertencias del LSP, con el código", diff = "🔀 Cambios de git sin confirmar",
    messages = "Mensajes de Neovim (:messages), útil si algo falló", quickfix = "La lista Quickfix",
    selection = "✂️ La selección visual",
    terminal = "🖥️ Lo último que salió en la terminal (p. ej. un error al correr el script)",
    this = "Selección o archivo (solo CLI; no aplica aquí)",
    viewport = "👁️ Solo el código visible en pantalla (ahorra tokens)",
  },
  ["interactions.chat.tools.groups"] = {
    agent = "Agente: ejecuta código y edita archivos por ti (pide permiso)",
    files = "Crear, leer y editar archivos",
  },
}

local function con_descripciones(opts)
  for ruta, tabla in pairs(descripciones) do
    local nodo = opts
    for parte in ruta:gmatch("[^.]+") do
      nodo[parte] = nodo[parte] or {}
      nodo = nodo[parte]
    end
    for clave, texto in pairs(tabla) do
      nodo[clave] = vim.tbl_deep_extend("force", nodo[clave] or {}, { description = texto })
    end
  end
  return opts
end

-- Selectores con snacks (el mismo del resto de Neovim). Sin esto CodeCompanion elegía
-- mini.pick porque mini.nvim está instalado, y su menú fallaba en los submenús.
local function con_snacks(opts)
  local sc = opts.interactions.chat.slash_commands or {}
  for _, nombre in ipairs({ "buffer", "fetch", "file", "help", "mcp", "skills", "skills-group", "symbols", "tools" }) do
    sc[nombre] = vim.tbl_deep_extend("force", sc[nombre] or {}, { opts = { provider = "snacks" } })
  end
  opts.interactions.chat.slash_commands = sc
  opts.display.action_palette.provider = "snacks"
  return opts
end

-- Entrada de ayuda para el menú de acciones (<leader>ap). Se pone de primera.
local entrada_ayuda = {
  name = "📖 Ayuda de la IA (español) …",
  interaction = " ",
  description = "Guía rápida, estado de la conexión y clave de API",
  type = "static",
  opts = { stop_context_insertion = true },
  picker = {
    prompt = "Ayuda de la IA",
    columns = { "description" },
    -- Función, no tabla: así lo esperan todos los selectores de CodeCompanion
    items = function()
      return {
        { name = "❓ Preguntarle a la IA cómo se usa", description = "Abre el chat con /ayuda: escribe tu duda y Ctrl+Enter",
          callback = function()
            if ia.listo() then
              vim.cmd("CodeCompanion /ayuda")
              require("config.ia_ayuda").listo_para_preguntar(require("codecompanion").last_chat())
            end
          end },
        { name = "📖 Guía rápida", description = "Atajos, instrucciones, revisar cambios y costos", callback = function() ia.ayuda() end },
        { name = "🩺 Estado de la IA", description = "Clave, conexión, Claude Code y últimos errores", callback = function() ia.estado() end },
        { name = "🔑 Guardar la clave de API", description = "Guarda la clave de Anthropic fuera del repositorio", callback = function() ia.guardar_clave() end },
      }
    end,
  },
}

-- Atajo que ejecuta un comando de CodeCompanion solo si el adaptador está listo
-- (en visual, «:» conserva la selección como rango).
local function con_ia(lhs, comando, desc, modo)
  modo = modo or "v"
  return {
    lhs,
    function()
      if not ia.listo() then
        return modo == "v" and "<Esc>" or ""
      end
      return modo == "v" and (":" .. comando .. "<cr>") or ("<cmd>" .. comando .. "<cr>")
    end,
    mode = modo, desc = desc, expr = true,
  }
end

-- Atajo para una instrucción de la carpeta prompts/ (por su alias).
local function instruccion(lhs, alias, desc, modo)
  return con_ia(lhs, "CodeCompanion /" .. alias, desc, modo)
end

-- 💬 Opciones del chat en un menú (<leader>ao y <leader>ap), para no tener que recordar / # @.
-- Abre el chat si hace falta; un comando / se ejecuta, y un # o @ se escribe en tu pregunta.
local orden_comandos = { "file", "buffer", "symbols", "fetch", "file-from-url", "skills", "rules", "compact",
  "save", "resume", "fork", "rename", "tools", "mcp", "mcp-prompts", "now", "help", "share" }
local orden_contexto = { "buffer", "buffers", "selection", "diagnostics", "diff", "terminal", "viewport",
  "messages", "quickfix" }

local function abrir_chat()
  local cc = require("codecompanion")
  local chat = cc.last_chat()
  if not chat then
    chat = cc.chat()
  elseif not chat.ui:is_visible() then
    chat.ui:open()
  end
  if chat and chat.ui.winnr and vim.api.nvim_win_is_valid(chat.ui.winnr) then
    vim.api.nvim_set_current_win(chat.ui.winnr)
  end
  return chat
end

-- Escribe el texto al final de tu pregunta y deja el cursor listo para seguir escribiendo.
local function escribir_en_chat(chat, texto)
  local buf, n = chat.bufnr, vim.api.nvim_buf_line_count(chat.bufnr)
  local ultima = vim.api.nvim_buf_get_lines(buf, n - 1, n, false)[1] or ""
  local sep = (ultima == "" or ultima:match("%s$")) and "" or " "
  vim.api.nvim_buf_set_text(buf, n - 1, #ultima, n - 1, #ultima, { sep .. texto .. " " })
  vim.api.nvim_win_set_cursor(chat.ui.winnr, { n, #ultima + #sep + #texto + 1 })
  vim.cmd("startinsert!")
end

local function opciones_del_chat()
  local cfg = require("codecompanion.config")
  local l = {}
  local sc = cfg.interactions.chat.slash_commands
  -- Sin servidores MCP configurados, /mcp y /mcp-prompts solo avisan «No servers found»
  local sin_mcp = vim.tbl_isempty((cfg.mcp or {}).servers or {})
  for _, n in ipairs(orden_comandos) do
    if sc[n] and not (sin_mcp and n:find("^mcp")) then
      l[#l + 1] = { texto = "/" .. n, desc = sc[n].description or "", accion = function(chat)
        require("codecompanion.interactions.chat.slash_commands").run(
          { label = "/" .. n, config = sc[n], type = "slash_command" }, chat)
      end }
    end
  end
  local ec = (cfg.interactions.shared or {}).editor_context or cfg.interactions.chat.editor_context or {}
  for _, n in ipairs(orden_contexto) do
    if ec[n] then
      l[#l + 1] = { texto = "#{" .. n .. "}", desc = ec[n].description or "",
        accion = function(chat) escribir_en_chat(chat, "#{" .. n .. "}") end }
    end
  end
  local grupos = cfg.interactions.chat.tools.groups or {}
  for _, n in ipairs({ "files", "agent" }) do
    if grupos[n] then
      l[#l + 1] = { texto = "@{" .. n .. "}", desc = "🛠️ " .. (grupos[n].description or ""),
        accion = function(chat) escribir_en_chat(chat, "@{" .. n .. "}") end }
    end
  end
  return l
end

local function usar_opcion(o)
  if not ia.listo() then
    return
  end
  local chat = abrir_chat()
  if chat then
    o.accion(chat)
  end
end

-- Envía la selección al chat con un encabezado en español (el de fábrica, «Here is some code from…»,
-- viene fijo en inglés) y el código en un bloque con su lenguaje.
local function seleccion_al_chat()
  if not ia.listo() then
    return
  end
  local desde, hasta = vim.fn.line("v"), vim.fn.line(".")
  if desde > hasta then
    desde, hasta = hasta, desde
  end
  vim.cmd("normal! " .. vim.api.nvim_replace_termcodes("<Esc>", true, false, true))
  local buf = vim.api.nvim_get_current_buf()
  local codigo = table.concat(vim.api.nvim_buf_get_lines(buf, desde - 1, hasta, false), "\n")
  local nombre = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":.")
  -- Con gp, el código de la respuesta reemplaza justo estas líneas
  require("config.ia_aplicar").recordar_seleccion(buf, desde, hasta)
  local chat = abrir_chat()
  if not chat then
    return
  end
  chat.prompt:add({
    content = ("Código de `%s` (líneas %d–%d):\n\n````%s\n%s\n````\n"):format(
      nombre, desde, hasta, vim.bo[buf].filetype, codigo),
  })
end

-- Comentar desde el menú de acciones: la selección, si la hay; si no, todo el archivo.
local entrada_comentar = {
  name = "📝 Comentar el código (selección o archivo)",
  interaction = " ",
  description = "Comentarios breves, rigurosos y en lenguaje sencillo; no cambia el código y los revisas uno por uno",
  type = "static",
  opts = { stop_context_insertion = true },
  callback = function(ctx)
    local sel = ctx and ctx.is_visual
    vim.schedule(function()
      require("config.ia_comentar").comentar(sel and ctx.start_line or nil, sel and ctx.end_line or nil)
    end)
  end,
}

-- Entrada «Opciones del chat» para el menú de acciones (<leader>ap). Va después de la ayuda.
local function entrada_opciones()
  local items = {}
  for _, o in ipairs(opciones_del_chat()) do
    items[#items + 1] = { name = o.texto, description = o.desc, callback = function() usar_opcion(o) end }
  end
  return {
    name = "💬 Opciones del chat (/ # @) …",
    interaction = " ",
    description = "Comandos, contexto y herramientas del chat, explicados",
    type = "static",
    opts = { stop_context_insertion = true },
    picker = { prompt = "💬 Opciones del chat", columns = { "description" }, items = function() return items end },
  }
end

-- 📝 Resumir y explicar en sencillo (<leader>az). Con texto seleccionado dentro del chat,
-- se pide en ese mismo chat; en cualquier otro búfer, con /resumir (prompts/22-resumir.md).
local function resumir(modo)
  local en_archivo = instruccion("<leader>az", "resumir", "", modo)[2]
  return {
    "<leader>az",
    function()
      if modo == "v" and vim.bo.filetype == "codecompanion" then
        local buf, lineas = vim.api.nvim_get_current_buf(), require("config.ia_resumir").seleccion()
        vim.schedule(function() require("config.ia_resumir").en_chat_codecompanion(buf, lineas) end)
        return "<Esc>"
      end
      return en_archivo()
    end,
    mode = modo, expr = true,
    desc = modo == "v" and "📝 Resumir y explicar en sencillo lo seleccionado (también en el chat)"
      or "📝 Resumir y explicar en sencillo el archivo o la nota",
  }
end

local function menu_opciones_chat()
  vim.ui.select(opciones_del_chat(), {
    prompt = "💬 Opciones del chat · / comando · # mostrar algo a la IA · @ dejar que actúe",
    format_item = function(o) return ("%-15s %s"):format(o.texto, o.desc) end,
    snacks = ia.select_largo(function(o) return o.texto .. "\n\n" .. o.desc end),
  }, function(o)
    if o then
      usar_opcion(o)
    end
  end)
end

return {
  "olimorris/codecompanion.nvim",
  version = "^20.0.0", -- el autor recomienda fijar la versión mayor
  dependencies = { "nvim-lua/plenary.nvim" },
  cmd = { "CodeCompanion", "CodeCompanionChat", "CodeCompanionActions" },
  init = function()
    ia.comandos() -- :IAClave, :IAEstado, :IAAyuda, disponibles desde el arranque
    require("config.ia_comentar").comandos() -- :IAComentar: comentar archivos largos por partes
    require("config.ia_gasto").comandos() -- :IASaldo: lo gastado y lo que queda
    ia.avisos() -- «La IA está trabajando…» y qué teclas usar al revisar cambios
    require("config.ia_aplicar").setup() -- gp / gP en el chat y <leader>ay: código al archivo
  end,
  keys = {
    -- 💬 chat · 🧩 código · 🔬 instrucciones científicas. CodeCompanion cobra por tokens (API de Anthropic):
    -- para explicar o revisar mucho, Copilot Chat (<leader>k) va incluido en la suscripción.
    { "<leader>aq", "<cmd>CodeCompanionChat Toggle<cr>", mode = "n", desc = "💬 Chat con IA (mostrar u ocultar)" },
    { "<leader>aq", seleccion_al_chat, mode = "v", desc = "💬 Enviar la selección al chat de IA" },
    con_ia("<leader>ae", "CodeCompanion", "🧩 Editar el archivo con IA (cambios revisables)", "n"),
    con_ia("<leader>ae", "CodeCompanion", "🧩 Editar la selección con IA (cambios revisables)", "v"),
    { "<leader>ap", "<cmd>CodeCompanionActions<cr>", mode = { "n", "v" }, desc = "🔬 Acciones e instrucciones científicas" },
    { "<leader>ao", menu_opciones_chat, desc = "💬 Opciones del chat: / comandos · # contexto · @ herramientas" },
    instruccion("<leader>ax", "explicar", "🧩 Explicar la selección (código o texto)"),
    instruccion("<leader>ax", "explicar", "🧩 Explicar el archivo o la nota (resumen breve)", "n"),
    resumir("v"),
    resumir("n"),
    instruccion("<leader>af", "corregir", "🧩 Corregir errores de la selección (cambios revisables)"),
    con_ia("<leader>aC", "IAComentar", "🧩 Comentar la selección: explica el porqué (revisable)", "v"),
    con_ia("<leader>aC", "IAComentar", "🧩 Comentar el archivo, aunque sea largo (revisable)", "n"),
    instruccion("<leader>aD", "documentar", "🧩 Documentar funciones: roxygen2, docstrings (revisable)"),
    instruccion("<leader>ar", "revisar", "🧩 Revisar la selección"),
    instruccion("<leader>ar", "revisar", "🧩 Revisar el archivo", "n"),
    instruccion("<leader>at", "pruebas", "🧩 Escribir pruebas de la selección"),
    instruccion("<leader>aL", "diagnosticos", "🧩 Explicar los diagnósticos de la selección"),
    instruccion("<leader>aL", "diagnosticos", "🧩 Explicar los diagnósticos del archivo", "n"),
    instruccion("<leader>aM", "mensaje", "🧩 Redactar el mensaje de commit", "n"),
    { "<leader>ah", function() ia.ayuda() end, desc = "📖 Guía rápida de la IA" },
    { "<leader>aE", function() ia.estado() end, desc = "🩺 Estado de la IA y errores" },
    { "<leader>ak", function() ia.guardar_clave() end, desc = "🔑 Guardar la clave de API" },
    { "<leader>am", function() ia.elegir_modelo() end, desc = "🧠 Cambiar el modelo de IA (Sonnet, Opus, Haiku, Fable)" },
    { "<leader>a$", function() require("config.ia_gasto").detalle() end, desc = "💵 Gasto de la IA y saldo que queda" },
  },
  config = function(_, opts)
    require("codecompanion").setup(opts)
    -- Con selección, solo se aplica lo que cambia dentro de ella
    require("config.ia_proteccion").codecompanion()
    -- /ayuda en el chat: se ve al elegirlo y funciona también escrito completo
    require("config.ia_ayuda").setup()
    -- Menú de acciones (<leader>ap) en español, con la ayuda y las opciones del chat de primeras
    require("config.ia_paleta").preparar({ entrada_ayuda, entrada_comentar, entrada_opciones() })
    ia.ajustar_ui()
    ia.traducir_titulos()
  end,
  opts = function()
    local adaptador = ia.adaptador_por_defecto()
    return con_snacks(con_descripciones({
      adapters = {
        http = {
          anthropic = function()
            local fabrica = require("codecompanion.adapters.http.anthropic")
            local lista_modelos = fabrica.schema.model.choices
            -- ia_gasto lee el consumo de cada respuesta para mostrar lo gastado y lo que queda
            return require("config.ia_gasto").vigilar(require("codecompanion.adapters").extend("anthropic", {
              env = { api_key = function() return ia.leer_clave() end },
              -- Los modelos nuevos firman su razonamiento con la conversación exacta. Pedir /ayuda (u otra
              -- instrucción, /rules o herramientas) a mitad del chat cambia el system prompt y Anthropic
              -- respondía «Error 400: Invalid signature in thinking block». Con drop_block descarta ese
              -- razonamiento viejo y contesta; los mensajes del chat se conservan.
              headers = { ["anthropic-beta"] = "thinking-binding-controls-2026-08-01" },
              handlers = {
                form_parameters = function(self, params, messages)
                  params = fabrica.handlers.form_parameters(self, params, messages)
                  local modelo = tostring(params.model or "")
                  -- Opus, Sonnet y Haiku desde 5.5 (en los 5.6 el error sale siempre), y Fable 5.1 y 5.2
                  if modelo:find("^claude%-%a+%-5%-[5-9]") or modelo:find("^claude%-fable%-5%-[12]") then
                    params.thinking = params.thinking or { type = "adaptive" } -- igual que omitirlo
                    if params.thinking.type == "adaptive" then
                      params.thinking.block_binding = { prefix_mismatch_behavior = "drop_block" }
                    end
                  end
                  return params
                end,
              },
              schema = {
                -- Largo máximo de cada respuesta. De fábrica son 4096 tokens mientras no carga la lista de
                -- modelos: al pedir «comenta este archivo» el código llegaba cortado (2026-12-21). Es un
                -- tope, no un gasto: se paga solo lo que la IA escribe.
                max_tokens = { default = 32000 },
                model = {
                  default = ia.modelo,
                  -- La lista de modelos se pide en segundo plano: codecompanion esperaba
                  -- bloqueado hasta 3 s y fallaba con «Timeout waiting for Anthropic models».
                  -- Sin clave no se pide (fallaría con errores en inglés).
                  choices = function(self)
                    if ia.hay_clave() then
                      local m = lista_modelos(self, { async = true })
                      if m and next(m) then
                        return m
                      end
                    end
                    return ia.modelos_basicos
                  end,
                },
              },
            }))
          end,
        },
      },
      opts = { language = "Spanish" }, -- idioma de las respuestas de la IA
      interactions = {
        chat = {
          adapter = adaptador,
          opts = {
            -- Se conserva la instrucción de fábrica (formato de bloques para los cambios) y se agrega el estilo.
            -- El perfil va en reglas/perfil.md, para no repetirlo.
            system_prompt = function(ctx)
              return ctx.default_system_prompt .. "\n\n" .. table.concat({
                "Additional context:",
                "All non-code text responses must be written in the " .. ctx.language .. " language.",
                "The user's current working directory is " .. ctx.cwd .. ".",
                "The current date is " .. ctx.date .. ".",
                "The user's Neovim version is " .. ctx.nvim_version .. ".",
                "The user is working on a " .. ctx.os .. " machine. Please respond with system specific commands if applicable.",
                "",
                "Estilo: lenguaje sencillo sin renunciar al rigor científico y técnico. Conserva unidades, supuestos,"
                  .. " límites del método e incertidumbre, y no presentes correlación como causalidad.",
                "Separa lo comprobado, lo inferido y lo recomendado cuando aplique. No inventes funciones,"
                  .. " parámetros, referencias ni resultados; si no estás seguro, dilo.",
                "",
                ia.comun().cambios,
              }, "\n")
            end,
          },
          roles = {
            user = "Yo",
            llm = function(adapter) return "IA (" .. (adapter.formatted_name or adapter.name) .. ")" end,
          },
          -- Ayuda en español dentro del chat (aparece también en el menú `?`)
          keymaps = {
            -- Una sola orden para enviar en todos los complementos de IA: Ctrl+Enter
            -- (en modo normal e insertar). Enter hace una nueva línea, como en cualquier texto.
            -- Sobre un bloque de código de la IA, lo lleva al archivo para revisarlo, como Ctrl+y.
            send = {
              modes = { n = "<C-CR>", i = "<C-CR>" },
              callback = function(chat) require("config.ia_aplicar").enviar_o_aplicar(chat) end,
            },
            -- Código de la respuesta al archivo, con revisión (config/ia_aplicar.lua)
            revisar_codigo = {
              modes = { n = "<C-y>" }, description = "Código al archivo (lo revisas)",
              callback = function() require("config.ia_aplicar").aplicar(false) end,
            },
            revisar_codigo_debajo = {
              modes = { n = "gP" }, description = "Código debajo del cursor",
              callback = function() require("config.ia_aplicar").aplicar(true) end,
            },
            -- Ocultas en el menú `?`: gp repite Ctrl+y, y ese menú falla con teclas del modo visual
            revisar_codigo_gp = {
              modes = { n = "gp" }, hide = true, description = "Código al archivo (igual que Ctrl+y)",
              callback = function() require("config.ia_aplicar").aplicar(false) end,
            },
            revisar_seleccionado = {
              modes = { x = "<C-y>" }, hide = true, description = "Llevar lo seleccionado al archivo (lo revisas)",
              callback = function() require("config.ia_aplicar").aplicar_seleccionado() end,
            },
            -- Cerrar, igual en todos los chats: Esc (sale de escribir) y luego q.
            -- Detener la respuesta pasa de q a Ctrl+c.
            close = { modes = { n = "q", i = "<C-c>" } },
            stop = { modes = { n = "<C-c>" } },
            -- } y { avanzan por párrafos, como en cualquier archivo. De fábrica cambiaban de chat y,
            -- con uno solo abierto, parecían dañadas (2026-12-21).
            next_chat = { modes = { n = "g}" } },
            previous_chat = { modes = { n = "g{" } },
            guia_ia = {
              modes = { n = "gh" }, description = "Guía rápida de la IA",
              callback = function() ia.ayuda() end,
            },
            estado_ia = {
              modes = { n = "gH" }, description = "Estado: clave, red, errores",
              callback = function() ia.estado() end,
            },
          },
        },
        inline = { adapter = adaptador },
        -- Ctrl+Enter acepta todos los cambios propuestos (antes g2) y Esc los rechaza (antes
        -- g3), igual que en Copilot y Claude Code. Sin esto, Esc dejaba el cambio en línea
        -- escrito en el archivo, como si se hubiera aceptado. También responden la
        -- aprobación de herramientas del chat.
        shared = {
          keymaps = {
            accept_change = { modes = { n = "<C-CR>" } },
            reject_change = { modes = { n = "<Esc>" } },
          },
        },
        -- Revisión de cambios (code review): aceptar también es Ctrl+Enter, no ga
        code_review = { keymaps = { accept = { modes = { n = "<C-CR>" } } } },
        -- Fecha en números: en Windows, «miércoles» sale en Latin-1 y Anthropic rechaza
        -- la petición con «invalid unicode code point» (error 400).
        opts = { date_format = "%Y-%m-%d" },
        -- Sin títulos automáticos de chat: serían llamadas extra que no pediste
        background = { adapter = "anthropic", chat = { callbacks = { on_ready = { enabled = false } } } },
      },
      prompt_library = {
        markdown = { dirs = { vim.fs.joinpath(vim.fn.stdpath("config"), "prompts") } },
      },
      -- Reglas: por defecto CodeCompanion enviaba ~/.claude/CLAUDE.md y el CLAUDE.md del proyecto en cada chat
      -- (unos 3 000 tokens, con instrucciones para Claude Code que aquí no aplican). Ahora va solo el perfil corto.
      rules = {
        perfil = {
          description = "Tu perfil y forma de trabajo (versión corta, va en cada chat)",
          files = { vim.fs.joinpath(vim.fn.stdpath("config"), "reglas", "perfil.md") },
        },
        proyecto = {
          description = "CLAUDE.md y AGENTS.md del proyecto (agrégalos con /rules cuando hagan falta)",
          files = { { path = "CLAUDE.md", parser = "claude" }, { path = "AGENTS.md", parser = "claude" } },
        },
        opts = { chat = { autoload = "perfil" }, inline = { autoload = "perfil" } },
      },
      display = {
        action_palette = {
          prompt = "Instrucción ",
          opts = { title = "Acciones de IA" }, -- incluye también las instrucciones de fábrica
        },
        chat = {
          -- Al final de cada respuesta: tokens, su costo, lo gastado en el mes y lo que queda
          token_count = function(tokens, adapter) return require("config.ia_gasto").texto_tokens(tokens, adapter) end,
          intro_message = "Ctrl+Enter envía · Ctrl+y revisa el código en tu archivo · ? atajos · ¿Dudas? /ayuda",
          -- Flotante, centrada y con bordes redondeados (antes, dividida abajo)
          window = { layout = "float", width = 0.85, height = 0.85, border = "rounded" },
          title = { text = { buffer = function(m) return m.title or "Chat con IA" end } },
          -- Ventanas flotantes (ayuda «?», depuración): casi todo el ancho; con 0,9 las
          -- líneas «tecla en los dos modos» se partían en pantallas de 89 columnas
          floating_window = { width = 0.96, border = "rounded" },
        },
        -- Caja de «Editar con IA»: Ctrl+Enter envía (como en todos los chats); Enter, nueva línea
        input = {
          title = "󰅂 Editar con IA", -- las teclas van en el pie de la caja (config/ia.lua)
          keymaps = {
            send = { modes = { n = "<C-CR>", i = "<C-CR>" }, description = "Enviar" },
            -- Esc solo pasa a modo normal (no se pierde lo escrito); q cierra, como en los chats
            close = { modes = { n = "q" }, description = "Cerrar (lo escrito se guarda)" },
            history_up = { description = "Instrucción anterior" },
            history_down = { description = "Instrucción siguiente" },
            change_adapter = { description = "Cambiar adaptador y modelo" },
          },
        },
      },
    }))
  end,
}
