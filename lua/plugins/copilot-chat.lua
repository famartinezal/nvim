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
  Summarize = "Please summarize the following text.",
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

-- Helper: lanza :CopilotChat con un prompt predefinido (funciona en normal y visual).
-- Con selección visual se envía solo lo seleccionado; sin selección, el archivo completo.
-- (Por defecto CopilotChat solo comparte la selección: en modo normal no enviaba nada.)
local function chat_cmd(name)
  return function()
    if vim.fn.mode():match("^[vV]") then
      vim.cmd("normal! " .. vim.api.nvim_replace_termcodes("<Esc>", true, false, true)) -- fija las marcas '< y '>
      vim.cmd("'<,'>CopilotChat" .. name)
    else
      require("CopilotChat.select").set(0) -- olvida una selección anterior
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
  Summarize = "✍️ Resumir el texto",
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
  local lista = {}
  for nombre, p in pairs(require("CopilotChat.config").prompts) do
    local texto = type(p) == "table" and (p.description or etiquetas[nombre]) or etiquetas[nombre]
    if p and texto then
      table.insert(lista, { nombre = nombre, texto = texto })
    end
  end
  -- Primero las instrucciones científicas, luego código y texto
  local orden = { ["🌍"] = 1, ["🔬"] = 1, ["🐘"] = 1, ["📡"] = 1, ["🌾"] = 1, ["📄"] = 1, ["🦀"] = 1, ["📋"] = 1,
    ["☁️"] = 1, ["💰"] = 1, ["🧹"] = 1, ["♻️"] = 1, ["🧩"] = 2, ["✍️"] = 3 }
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
    if e.nombre == "Commit" then
      vim.cmd("CopilotChatCommit") -- usa los cambios preparados en Git, no el archivo
    elseif visual then
      vim.cmd("CopilotChat" .. e.nombre)
    else
      vim.cmd("CopilotChat" .. e.nombre .. " #buffer:active")
    end
  end)
end

-- Pregunta libre (usa la selección visual si existe).
local function ask_input()
  if vim.fn.mode():match("^[vV]") then
    vim.cmd("normal! " .. vim.api.nvim_replace_termcodes("<Esc>", true, false, true)) -- adjunta la selección
  else
    require("CopilotChat.select").set(0) -- sin selección: no adjuntar una selección anterior
  end
  -- Misma caja que <leader>ki (varias líneas, Ctrl+Enter envía); antes era la línea de órdenes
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

    -- Keymap suite bajo <leader>k (chat control + acciones de código + utilidades).
    keys = {
      -- Chat control
      { "<leader>kk", "<cmd>CopilotChatToggle<cr>", mode = { "n", "v" }, desc = "💬 Abrir o cerrar el chat" },
      {
        "<leader>ki",
        function() require("config.copilot_generate").abrir() end,
        mode = { "n", "v" },
        desc = "🧩 Generar código en el cursor (describe lo que necesitas)",
      },
      {
        "<leader>kq",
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
      { "<leader>ke", chat_cmd("Explain"), mode = { "n", "v" }, desc = "🧩 Explicar el código o resumir el texto (notas)" },
      { "<leader>kr", chat_cmd("Review"), mode = { "n", "v" }, desc = "🧩 Revisar el código y sugerir mejoras" },
      { "<leader>kf", chat_cmd("FixCode"), mode = { "n", "v" }, desc = "🧩 Corregir el código" },
      { "<leader>kF", chat_cmd("FixError"), mode = { "n", "v" }, desc = "🧩 Explicar y resolver un mensaje de error" },
      { "<leader>kt", chat_cmd("Tests"), mode = { "n", "v" }, desc = "🧩 Generar pruebas unitarias" },
      { "<leader>kT", chat_cmd("Refactor"), mode = { "n", "v" }, desc = "🧩 Reestructurar el código (más claro, mismo resultado)" },
      { "<leader>kn", chat_cmd("BetterNamings"), mode = { "n", "v" }, desc = "🧩 Proponer mejores nombres de variables y funciones" },
      { "<leader>kd", chat_cmd("Documentation"), mode = { "n", "v" }, desc = "🧩 Documentar el código (docstrings)" },

      -- Built-in prompts del plugin
      {
        "<leader>ko",
        chat_cmd("Optimize"),
        mode = { "n", "v" },
        desc = "🧩 Optimizar la velocidad o el uso de memoria",
      },
      {
        "<leader>kc",
        "<cmd>CopilotChatCommit<cr>",
        mode = "n",
        desc = "🧩 Redactar el mensaje de commit (cambios preparados en Git)",
      },

      -- Utilidades de texto
      { "<leader>kz", chat_cmd("Summarize"), mode = { "n", "v" }, desc = "✍️ Resumir el texto" },
      { "<leader>ks", chat_cmd("Spelling"), mode = { "n", "v" }, desc = "✍️ Corregir ortografía y gramática" },
      { "<leader>kW", chat_cmd("Wording"), mode = { "n", "v" }, desc = "✍️ Mejorar la redacción" },
      { "<leader>kC", chat_cmd("Concise"), mode = { "n", "v" }, desc = "✍️ Hacer el texto más breve" },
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
        -- Ctrl+Enter envía, igual que en CodeCompanion; Enter hace nueva línea
        submit_prompt = { normal = "<C-CR>", insert = "<C-CR>" },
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
