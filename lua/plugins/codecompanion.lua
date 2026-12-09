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
--   anthropic   → API de Anthropic, cobra por tokens (por defecto si hay clave).
--   claude_code → Claude Code con el plan Max, por ACP. Requiere instalar una vez:
--                 npm install -g @agentclientprotocol/claude-agent-acp
--                 En el chat, `ga` cambia de adaptador.

local ia = require("config.ia")

-- Descripciones en español de atajos, comandos y contextos (se ven en la ayuda `?` del
-- chat y en el autocompletado). Solo claves que ya existen en codecompanion.
local descripciones = {
  ["interactions.chat.keymaps"] = {
    options = "Opciones y atajos", completion = "Abrir el menú de autocompletado",
    send = "Enviar el mensaje", regenerate = "Repetir la última respuesta",
    close = "Cerrar el chat", stop = "Detener la respuesta",
    clear = "Borrar todos los mensajes del chat", codeblock = "Insertar un bloque de código vacío",
    yank_code = "Copiar el código del último bloque", sync_all = "Sincronizar un contexto en vivo (sí/no)",
    sync_diff = "Sincronizar solo los cambios de un contexto (sí/no)", next_chat = "Chat siguiente",
    previous_chat = "Chat anterior", next_header = "Ir al encabezado siguiente",
    previous_header = "Ir al encabezado anterior", change_adapter = "Cambiar adaptador y modelo",
    fold_code = "Plegar los bloques de código", debug = "Ver información de depuración del chat",
    system_prompt = "Activar o desactivar las instrucciones de sistema", rules = "Quitar reglas del chat",
    clear_approvals = "Olvidar los permisos dados a herramientas",
    yolo_mode = "Elegir cómo se aprueban las herramientas",
    goto_file_under_cursor = "Abrir el archivo bajo el cursor",
    copilot_stats = "Ver el uso de Copilot", tool_call_details = "Ver la herramienta bajo el cursor",
    scroll_chat_down = "Bajar media página", scroll_chat_up = "Subir media página",
    scroll_chat_jump = "Ir al final del chat (o al inicio si ya estás al final)",
    _btw = "Enviar un mensaje mientras responde",
  },
  ["interactions.inline.keymaps"] = { stop = "Detener la petición" },
  ["interactions.shared.keymaps"] = {
    view_diff = "Ver el cambio propuesto o la herramienta", always_accept = "Aceptar siempre en este archivo",
    accept_change = "Aceptar todos los cambios", reject_change = "Rechazar todos los cambios",
    cancel = "Cancelar las herramientas pendientes", accept_hunk = "Aceptar el cambio del cursor",
    reject_hunk = "Rechazar el cambio del cursor", undo_hunk = "Deshacer la última decisión",
    next_hunk = "Cambio siguiente", previous_hunk = "Cambio anterior", show_keymaps = "Ver estas teclas",
  },
  ["interactions.chat.slash_commands"] = {
    acp_session_options = "Opciones de la sesión del agente (modo, razonamiento)",
    buffer = "Insertar búferes abiertos", command = "Cambiar el comando que inicia el agente",
    compact = "Resumir el historial para liberar contexto", fetch = "Insertar el contenido de una página web",
    file = "Insertar un archivo", ["file-from-url"] = "Insertar un archivo desde una URL",
    fork = "Copiar este chat en uno nuevo", help = "Insertar una página de ayuda de Neovim",
    mcp = "Activar o desactivar servidores MCP", ["mcp-prompts"] = "Insertar una instrucción de un servidor MCP",
    now = "Insertar la fecha y la hora", rename = "Renombrar la sesión", resume = "Retomar una sesión anterior",
    rules = "Insertar reglas", save = "Guardar el chat como sesión", skills = "Agregar una habilidad",
    ["skills-group"] = "Agregar un grupo de habilidades", symbols = "Insertar los símbolos de un archivo",
    tools = "Agregar herramientas al chat", share = "Compartir el chat en un Gist de GitHub (requiere token)",
  },
  ["interactions.shared.editor_context"] = {
    buffer = "Compartir el archivo actual", buffers = "Compartir todos los archivos abiertos",
    code_review = "Compartir tus comentarios de revisión pendientes",
    diagnostics = "Compartir los diagnósticos y el código del archivo", diff = "Compartir el diff de git",
    messages = "Compartir el historial de mensajes de Neovim", quickfix = "Compartir la lista Quickfix",
    selection = "Compartir la selección visual", terminal = "Compartir la última salida de la terminal",
    this = "Selección si la hay; si no, el archivo actual (solo CLI)",
    viewport = "Compartir el código visible en pantalla",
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
    items = {
      { name = "📖 Guía rápida", description = "Atajos, instrucciones, revisar cambios y costos", callback = function() ia.ayuda() end },
      { name = "🩺 Estado de la IA", description = "Clave, conexión, Claude Code y últimos errores", callback = function() ia.estado() end },
      { name = "🔑 Guardar la clave de API", description = "Guarda la clave de Anthropic fuera del repositorio", callback = function() ia.guardar_clave() end },
    },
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

return {
  "olimorris/codecompanion.nvim",
  version = "^20.0.0", -- el autor recomienda fijar la versión mayor
  dependencies = { "nvim-lua/plenary.nvim" },
  cmd = { "CodeCompanion", "CodeCompanionChat", "CodeCompanionActions" },
  init = function()
    ia.comandos() -- :IAClave, :IAEstado, :IAAyuda, disponibles desde el arranque
    ia.avisos() -- «La IA está trabajando…» y qué teclas usar al revisar cambios
  end,
  keys = {
    { "<leader>aq", "<cmd>CodeCompanionChat Toggle<cr>", mode = "n", desc = "Chat con IA (mostrar u ocultar)" },
    { "<leader>aq", ":CodeCompanionChat Add<cr>", mode = "v", desc = "Enviar la selección al chat de IA" },
    con_ia("<leader>ae", "CodeCompanion", "Editar el archivo con IA", "n"),
    con_ia("<leader>ae", "CodeCompanion", "Editar la selección con IA", "v"),
    { "<leader>ap", "<cmd>CodeCompanionActions<cr>", mode = { "n", "v" }, desc = "Menú de acciones de IA" },
    instruccion("<leader>ax", "explicar", "IA: explicar la selección"),
    instruccion("<leader>af", "corregir", "IA: corregir errores de la selección"),
    instruccion("<leader>aD", "documentar", "IA: documentar la selección"),
    instruccion("<leader>ar", "revisar", "IA: revisar la selección"),
    instruccion("<leader>at", "pruebas", "IA: escribir pruebas"),
    instruccion("<leader>aL", "diagnosticos", "IA: explicar los diagnósticos"),
    instruccion("<leader>aM", "mensaje", "IA: mensaje de commit", "n"),
    { "<leader>ah", function() ia.ayuda() end, desc = "IA: guía rápida" },
    { "<leader>aE", function() ia.estado() end, desc = "IA: estado y errores" },
    { "<leader>ak", function() ia.guardar_clave() end, desc = "IA: guardar la clave de API" },
  },
  config = function(_, opts)
    require("codecompanion").setup(opts)
    -- El menú de acciones muestra las entradas en orden de llegada, sin ordenar:
    -- la ayuda se agrega al inicio de las acciones fijas para que salga de primera.
    local ok, fijas = pcall(require, "codecompanion.action_palette.static")
    if ok and type(fijas) == "table" then
      table.insert(fijas, 1, entrada_ayuda)
    end
    ia.ajustar_ui()
    ia.traducir_titulos()
  end,
  opts = function()
    local adaptador = ia.adaptador_por_defecto()
    return con_descripciones({
      adapters = {
        http = {
          anthropic = function()
            local lista_modelos = require("codecompanion.adapters.http.anthropic").schema.model.choices
            return require("codecompanion.adapters").extend("anthropic", {
              env = { api_key = function() return ia.leer_clave() end },
              schema = {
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
            })
          end,
        },
      },
      opts = { language = "Spanish" }, -- idioma de las respuestas de la IA
      interactions = {
        chat = {
          adapter = adaptador,
          roles = {
            user = "Yo",
            llm = function(adapter) return "IA (" .. (adapter.formatted_name or adapter.name) .. ")" end,
          },
          -- Ayuda en español dentro del chat (aparece también en el menú `?`)
          keymaps = {
            guia_ia = {
              modes = { n = "gh" }, description = "📖 Guía rápida de la IA (español)",
              callback = function() ia.ayuda() end,
            },
            estado_ia = {
              modes = { n = "gH" }, description = "🩺 Estado de la IA: clave, conexión y errores",
              callback = function() ia.estado() end,
            },
          },
        },
        inline = { adapter = adaptador },
        -- Fecha en números: en Windows, «miércoles» sale en Latin-1 y Anthropic rechaza
        -- la petición con «invalid unicode code point» (error 400).
        opts = { date_format = "%Y-%m-%d" },
        -- Sin títulos automáticos de chat: serían llamadas extra que no pediste
        background = { adapter = "anthropic", chat = { callbacks = { on_ready = { enabled = false } } } },
      },
      prompt_library = {
        markdown = { dirs = { vim.fs.joinpath(vim.fn.stdpath("config"), "prompts") } },
      },
      display = {
        action_palette = {
          prompt = "Instrucción ",
          opts = { title = "Acciones de IA" }, -- incluye también las instrucciones de fábrica
        },
        chat = {
          intro_message = "Escribe y envía con <CR> (normal) o <C-s> (insertar) · ? atajos · :IAAyuda guía",
          window = { width = 0.4 },
          title = { text = { buffer = function(m) return m.title or "Chat con IA" end } },
        },
        -- Caja de «Editar con IA»: Enter envía también en modo insertar
        input = {
          title = "󰅂 Editar con IA", -- las teclas van en el pie de la caja (config/ia.lua)
          keymaps = {
            send = { modes = { n = { "<CR>", "<C-s>" }, i = { "<CR>", "<C-s>" } }, description = "Enviar" },
            close = { modes = { n = { "q", "<Esc>" }, i = "<Esc>" }, description = "Cerrar (lo escrito se guarda)" },
            history_up = { description = "Instrucción anterior" },
            history_down = { description = "Instrucción siguiente" },
            change_adapter = { description = "Cambiar adaptador y modelo" },
          },
        },
      },
    })
  end,
}
