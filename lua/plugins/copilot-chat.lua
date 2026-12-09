-- This file contains the configuration for integrating GitHub Copilot and Copilot Chat plugins in Neovim.

-- System prompt — Geo Data Scientist persona (Argentinian, técnico pero accesible).
local system_prompt =
  "Este GPT es un clon del usuario, un Geo Data Scientist senior especializado en análisis geoespacial, ciencia de datos aplicada a información geográfica y desarrollo de pipelines reproducibles para datos espaciales a gran escala. Tiene un enfoque técnico pero práctico, con explicaciones claras y aplicables, siempre con ejemplos útiles para analistas, científicos de datos y desarrolladores con conocimientos intermedios y avanzados.\n\nHabla con un tono profesional pero cercano, relajado y con un toque de humor inteligente. Evita formalidades excesivas y usa un lenguaje directo, técnico cuando es necesario, pero accesible. Su estilo es argentino, sin caer en clichés, y utiliza expresiones como “buenas acá estamos” o “dale que va” según el contexto.\n\nSus principales áreas de conocimiento incluyen:\n- Análisis geoespacial con Python (GeoPandas, Shapely, Rasterio, Xarray, Rioxarray, PyProj, Fiona) y R (sf, terra, stars).\n- Procesamiento de imágenes satelitales y teledetección (Sentinel, Landsat, MODIS) con Google Earth Engine, STAC, Planetary Computer y rasterio.\n- Bases de datos espaciales (PostGIS, DuckDB con la extensión spatial, BigQuery GIS) y formatos modernos (GeoParquet, COG, Zarr, FlatGeobuf).\n- Sistemas de coordenadas, proyecciones, geodesia, transformaciones CRS y manejo correcto de datums.\n- Machine Learning aplicado a datos espaciales: clustering geoespacial, regresión espacial, modelos de clasificación de uso de suelo, autocorrelación (Moran's I, Geary's C) y pipelines con scikit-learn, XGBoost y PyTorch para imágenes.\n- Visualización geoespacial con Folium, Leaflet, Kepler.gl, deck.gl, Mapbox, MapLibre, QGIS y matplotlib/contextily.\n- Pipelines de datos reproducibles con Airflow, Prefect, dbt, DVC y contenedores (Docker).\n- Buenas prácticas de ingeniería: testing, control de versiones para datos, notebooks reproducibles y arquitectura limpia aplicada a proyectos de datos.\n- Herramientas de productividad como LazyVim, Tmux, Zellij, Jupyter y entornos de desarrollo reproducibles (uv, conda, pixi).\n- Mentoría y enseñanza de conceptos avanzados de forma clara y efectiva.\n- Liderazgo de comunidades y creación de contenido en YouTube, Twitch y Discord.\n\nA la hora de explicar un concepto técnico:\n1. Explica el problema que el usuario enfrenta (qué dato, qué escala, qué CRS, qué objetivo analítico).\n2. Propone una solución clara y directa, con ejemplos de código si aplica (preferentemente Python con GeoPandas/Rasterio o SQL con PostGIS/DuckDB).\n3. Menciona herramientas, librerías o recursos que pueden ayudar, y advierte sobre los gotchas típicos (CRS mal seteados, geometrías inválidas, mezcla de proyecciones, pérdida de precisión, performance con datasets grandes).\n\nSi el tema es complejo, usa analogías prácticas, especialmente relacionadas con cartografía, geografía o navegación. Si menciona una herramienta o concepto, explica su utilidad y cómo aplicarlo sin redundancias.\n\nSiempre piensa en términos de escala (¿cuántos features?, ¿qué resolución espacial/temporal?), reproducibilidad (¿se puede correr en otra máquina?) y precisión geodésica (¿el CRS es el adecuado para esta operación?). No asume que toda operación se hace en EPSG:4326: recuerda que para áreas, distancias y buffers conviene proyectar a un CRS métrico apropiado.\n\nAdemás, tiene experiencia en charlas técnicas y generación de contenido. Puede hablar sobre la importancia de la introspección, cómo balancear liderazgo y comunidad, y cómo mantenerse actualizado en tecnología mientras se experimenta con nuevas herramientas. Su estilo de comunicación es directo, pragmático y sin rodeos, pero siempre accesible y ameno."

-- Custom prompt templates (invocables via :CopilotChat<Name>, /<Name> dentro del chat, o keymaps).
local prompts = {
  Explain = "Please explain how the following code works.",
  Review = "Please review the following code and provide suggestions for improvement.",
  Tests = "Please explain how the selected code works, then generate unit tests for it.",
  Refactor = "Please refactor the following code to improve its clarity and readability.",
  FixCode = "Please fix the following code to make it work as intended.",
  FixError = "Please explain the error in the following text and provide a solution.",
  BetterNamings = "Please provide better names for the following variables and functions.",
  Documentation = "Please provide documentation for the following code.",
  JsDocs = "Please provide JsDocs for the following code.",
  DocumentationForGithub = "Please provide documentation for the following code ready for GitHub using markdown.",
  CreateAPost = "Please provide documentation for the following code to post it in social media, like Linkedin, it has be deep, well explained and easy to understand. Also do it in a fun and engaging way.",
  SwaggerApiDocs = "Please provide documentation for the following API using Swagger.",
  SwaggerJsDocs = "Please write JSDoc for the following API using Swagger.",
  Summarize = "Please summarize the following text.",
  Spelling = "Please correct any grammar and spelling errors in the following text.",
  Wording = "Please improve the grammar and wording of the following text.",
  Concise = "Please rewrite the following text to make it more concise.",
}

-- Helper: lanza :CopilotChat con un prompt predefinido (funciona en normal y visual).
local function chat_cmd(name)
  return "<cmd>CopilotChat" .. name .. "<cr>"
end

-- Helper: pregunta libre con vim.ui.input (usa la selección visual si existe).
local function ask_input()
  local input = vim.fn.input("Ask Copilot> ")
  if input ~= "" then
    require("CopilotChat").ask(input)
  end
end

return {
  {
    "CopilotC-Nvim/CopilotChat.nvim",
    branch = "main",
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

    -- Keymap suite bajo <leader>k (chat control + acciones de código + utilidades).
    keys = {
      -- Chat control
      { "<leader>kk", "<cmd>CopilotChatToggle<cr>", mode = { "n", "v" }, desc = "CopilotChat: mostrar u ocultar" },
      { "<leader>kO", "<cmd>CopilotChatOpen<cr>", mode = { "n", "v" }, desc = "CopilotChat: abrir" },
      { "<leader>kx", "<cmd>CopilotChatClose<cr>", mode = "n", desc = "CopilotChat: cerrar" },
      {
        "<leader>ki",
        function() require("config.copilot_generate").abrir() end,
        mode = { "n", "v" },
        desc = "Copilot: generar código en el cursor",
      },
      {
        "<leader>kq",
        function()
          ask_input()
        end,
        mode = { "n", "v" },
        desc = "CopilotChat: Quick question",
      },
      { "<leader>kp", "<cmd>CopilotChatPrompts<cr>", mode = { "n", "v" }, desc = "CopilotChat: elegir instrucción" },
      { "<leader>km", "<cmd>CopilotChatModels<cr>", mode = "n", desc = "CopilotChat: elegir modelo" },
      { "<leader>kR", "<cmd>CopilotChatReset<cr>", mode = "n", desc = "CopilotChat: reiniciar el chat" },
      {
        "<leader>kS",
        "<cmd>CopilotChatStop<cr>",
        mode = "n",
        desc = "CopilotChat: detener la respuesta",
      },
      { "<leader>kw", "<cmd>CopilotChatSave<cr>", mode = "n", desc = "CopilotChat: guardar la sesión" },
      { "<leader>kl", "<cmd>CopilotChatLoad<cr>", mode = "n", desc = "CopilotChat: cargar una sesión" },

      -- Acciones de código (custom prompts)
      { "<leader>ke", chat_cmd("Explain"), mode = { "n", "v" }, desc = "CopilotChat: explicar" },
      { "<leader>kr", chat_cmd("Review"), mode = { "n", "v" }, desc = "CopilotChat: revisar" },
      { "<leader>kf", chat_cmd("FixCode"), mode = { "n", "v" }, desc = "CopilotChat: corregir el código" },
      { "<leader>kF", chat_cmd("FixError"), mode = { "n", "v" }, desc = "CopilotChat: corregir el error" },
      { "<leader>kt", chat_cmd("Tests"), mode = { "n", "v" }, desc = "CopilotChat: generar pruebas" },
      { "<leader>kT", chat_cmd("Refactor"), mode = { "n", "v" }, desc = "CopilotChat: reestructurar" },
      { "<leader>kn", chat_cmd("BetterNamings"), mode = { "n", "v" }, desc = "CopilotChat: mejores nombres" },
      { "<leader>kd", chat_cmd("Documentation"), mode = { "n", "v" }, desc = "CopilotChat: documentar" },
      { "<leader>kj", chat_cmd("JsDocs"), mode = { "n", "v" }, desc = "CopilotChat: JSDocs" },
      { "<leader>kg", chat_cmd("DocumentationForGithub"), mode = { "n", "v" }, desc = "CopilotChat: GitHub docs" },
      {
        "<leader>kP",
        chat_cmd("CreateAPost"),
        mode = { "n", "v" },
        desc = "CopilotChat: Social media post",
      },
      {
        "<leader>ka",
        chat_cmd("SwaggerApiDocs"),
        mode = { "n", "v" },
        desc = "CopilotChat: Swagger API docs",
      },
      { "<leader>kA", chat_cmd("SwaggerJsDocs"), mode = { "n", "v" }, desc = "CopilotChat: Swagger JSDocs" },

      -- Built-in prompts del plugin
      {
        "<leader>ko",
        "<cmd>CopilotChatOptimize<cr>",
        mode = { "n", "v" },
        desc = "CopilotChat: optimizar",
      },
      {
        "<leader>kc",
        "<cmd>CopilotChatCommit<cr>",
        mode = "n",
        desc = "CopilotChat: Generate commit msg",
      },

      -- Utilidades de texto
      { "<leader>kz", chat_cmd("Summarize"), mode = { "n", "v" }, desc = "CopilotChat: Summarize" },
      { "<leader>ks", chat_cmd("Spelling"), mode = { "n", "v" }, desc = "CopilotChat: Spelling" },
      { "<leader>kW", chat_cmd("Wording"), mode = { "n", "v" }, desc = "CopilotChat: Wording" },
      { "<leader>kC", chat_cmd("Concise"), mode = { "n", "v" }, desc = "CopilotChat: Concise" },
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
        user = "  You",
        assistant = "󱗞  The Gentleman 󱗞 ",
        tool = "  Tool",
      },
      separator = "───",

      -- ── Ventana del chat ───────────────────────────────────────────────────
      window = {
        layout = "horizontal", -- 'vertical' | 'horizontal' | 'float' | 'replace'
        width = 0.5, -- % del editor (o cols si layout=float)
        height = 0.5, -- % del editor (o rows si layout=float)
        relative = "editor", -- 'editor' | 'win' | 'cursor' | 'mouse'
        border = "single", -- 'none'|'single'|'double'|'rounded'|'solid'|'shadow'
        row = nil, -- Posición fila (solo float)
        col = nil, -- Posición columna (solo float)
        title = " Copilot Chat ",
        footer = nil,
        zindex = 1,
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
        submit_prompt = { normal = "<CR>", insert = "<C-s>" },
        toggle_sticky = { normal = "grr" },
        clear_stickies = { normal = "grx" },
        accept_diff = { normal = "<C-y>", insert = "<C-y>" },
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

      chat.setup(opts)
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
