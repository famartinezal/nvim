-- Ayudas en español para CodeCompanion: clave de API, diagnóstico, guía rápida y avisos.
--
-- Comandos (existen desde el arranque, aunque CodeCompanion aún no esté cargado):
--   :IAClave   guarda la clave de API de Anthropic (se escribe oculta)
--   :IAEstado  revisa clave, conexión, Claude Code y últimos errores
--   :IAAyuda   guía rápida: cómo usar el chat, la edición en línea y el diff
--
-- La clave se guarda en un archivo fuera del repositorio. Nunca se escribe en el código
-- ni en ANTHROPIC_API_KEY: esa variable haría que Claude Code cobre por la API en vez de
-- usar el plan Max.

local M = {}

M.archivo_clave = vim.fs.joinpath(vim.fn.stdpath("data"), "codecompanion", "anthropic_key")
M.modelo = "claude-sonnet-5-5"
-- Modelos que se muestran mientras llega la lista completa de Anthropic
M.modelos_basicos = {
  ["claude-sonnet-5-5"] = { formatted_name = "Claude Sonnet 5.5" },
  ["claude-opus-5-5"] = { formatted_name = "Claude Opus 5.5" },
  ["claude-haiku-5-5"] = { formatted_name = "Claude Haiku 5.5" },
}
M.registro = vim.fs.joinpath(vim.fn.stdpath("data"), "codecompanion.log")

local function avisar(msg, nivel, extra)
  vim.notify(msg, nivel or vim.log.levels.INFO, vim.tbl_extend("force", { title = "IA" }, extra or {}))
end

function M.hay_clave()
  return vim.fn.filereadable(M.archivo_clave) == 1 and vim.fn.getfsize(M.archivo_clave) > 0
end

function M.hay_claude_acp()
  return vim.fn.executable("claude-agent-acp") == 1
end

--- Adaptador por defecto: la API de Anthropic si hay clave; si no, Claude Code (plan Max)
--- cuando su puente ACP está instalado.
function M.adaptador_por_defecto()
  if not M.hay_clave() and M.hay_claude_acp() then
    return "claude_code"
  end
  return "anthropic"
end

--- ¿Se puede usar este adaptador? Si es la API de Anthropic y falta la clave, explica qué
--- hacer y devuelve false (así no se manda una petición que fallará).
function M.listo(adaptador)
  adaptador = adaptador or M.adaptador_por_defecto()
  if adaptador == "anthropic" and not M.hay_clave() then
    avisar("Falta la clave de API de Anthropic: ejecuta :IAClave.\n"
      .. "Para usar tu plan Max en su lugar, mira «Usar el plan Max» en :IAAyuda.", vim.log.levels.ERROR)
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
function M.flotante(titulo, lineas)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lineas)
  vim.bo[buf].filetype = "markdown"
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  local ancho = math.min(90, vim.o.columns - 4)
  local alto = math.min(#lineas, vim.o.lines - 6)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor", width = ancho, height = alto,
    row = math.floor((vim.o.lines - alto) / 2) - 1, col = math.floor((vim.o.columns - ancho) / 2),
    border = "rounded", title = " " .. titulo .. " ", title_pos = "center",
    footer = " q: cerrar ", footer_pos = "right",
  })
  vim.wo[win].wrap = true
  vim.wo[win].conceallevel = 2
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
  fila(M.hay_claude_acp(), "Claude Code (plan Max) en el chat: " .. (M.hay_claude_acp() and "puente ACP instalado"
    or "falta el puente `claude-agent-acp` (ver `:IAAyuda`)"))
  fila(not vim.env.ANTHROPIC_API_KEY, "Variable ANTHROPIC_API_KEY: " .. (vim.env.ANTHROPIC_API_KEY
    and "**definida**: Claude Code cobrará por la API. Bórrala." or "no definida (bien)"))
  fila(true, ("Adaptador por defecto: `%s`, modelo `%s`"):format(M.adaptador_por_defecto(), M.modelo))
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
  "- En un diff de la IA: `?` muestra las teclas.",
  "",
  "## Las tres formas de usarla",
  "| Atajo | Qué hace |",
  "|---|---|",
  "| `<leader>aq` | **Chat** al lado del código. En visual: envía la selección al chat |",
  "| `<leader>ae` | **Editar en línea**: describe el cambio y la IA modifica el archivo |",
  "",
  "En la caja de «Editar con IA»: `Enter` envía, `Esc` cierra, `ga` (modo normal) cambia de",
  "modelo. Sin selección, la IA puede cambiar todo el archivo.",
  "",
  "**Seguir el hilo:** si preguntas, responde en una ventana flotante. Pulsa `r` para",
  "responderle: se abre la caja en «Seguir la conversación». También puedes abrir la caja",
  "(`<leader>ae`) y pulsar `↑`. `↓` vuelve a una conversación nueva. Para conversaciones",
  "largas, mejor el chat (`<leader>aq`).",
  "| `<leader>ap` | **Menú de acciones**: instrucciones en español y las de fábrica (en inglés) |",
  "",
  "## Instrucciones rápidas (selecciona código en modo visual)",
  "| Atajo | Acción |",
  "|---|---|",
  "| `<leader>ax` | Explicar el código |",
  "| `<leader>af` | Corregir errores (te muestra el diff) |",
  "| `<leader>aD` | Documentar (roxygen2, docstrings…) |",
  "| `<leader>ar` | Revisar: errores, rendimiento y datos geográficos |",
  "| `<leader>at` | Escribir pruebas (testthat, pytest) |",
  "| `<leader>aL` | Explicar los diagnósticos del LSP |",
  "| `<leader>aM` | Mensaje de commit (en modo normal, con lo preparado en git) |",
  "",
  "En el menú de acciones también están «Optimizar» y «Comentarios en español», y las de",
  "fábrica: Explain, Fix code, Explain LSP diagnostics, Commit message, entre otras.",
  "",
  "## Revisar los cambios que propone (diff en línea)",
  "| Tecla | Acción |",
  "|---|---|",
  "| `}` / `{` | Cambio siguiente / anterior |",
  "| `ga` / `gr` | Aceptar / rechazar el cambio del cursor |",
  "| `g2` / `g3` | Aceptar / rechazar todos los que quedan |",
  "| `u` | Deshacer la última decisión |",
  "| `?` | Ver todas las teclas |",
  "",
  "## Dentro del chat",
  "- Escribe y envía con `<CR>` (normal) o `<C-s>` (insertar). `q` detiene la respuesta.",
  "- `#{buffer}` comparte el archivo; `#{diagnostics}` sus errores; `#{diff}` el diff de git.",
  "- `/file`, `/buffer`, `/fetch` (una página web), `/now` (fecha), `/compact` (resume el chat).",
  "- `/save` y `/resume` guardan y retoman chats; `/share` sube el chat a un Gist (pide token de GitHub).",
  "- `@{files}` deja que la IA lea y edite archivos; `@{agent}` además ejecuta comandos (pide permiso).",
  "- `ga` cambia de modelo o de adaptador; `?` muestra todas las teclas.",
  "",
  "## Usar el plan Max (sin gastar API)",
  "Instala el puente de Claude Code una vez (PowerShell):",
  "`npm install -g @agentclientprotocol/claude-agent-acp`",
  "Luego, en el chat, `ga` → `claude_code`. Usa la sesión que ya tienes en Claude Code.",
  "",
  "## Costos",
  "Con la API, cada mensaje cuesta según los tokens (se muestran al final de cada respuesta).",
  "El límite de 200 USD que pusiste en la consola de Anthropic protege tu gasto.",
}

function M.ayuda()
  M.flotante("IA: guía rápida", M.guia)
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
    avisar("Revisa los cambios: } siguiente · ga aceptar · gr rechazar · g2 todos · g3 ninguno · ? ayuda",
      vim.log.levels.INFO, { id = "ia_progreso", timeout = 8000 })
  end)
end

--- Ajusta las ventanas de la edición en línea para que se entiendan solas:
--- * Caja «Editar con IA»: centrada, ancha, con las teclas en el pie. Al enviarla vuelve a
---   modo normal (si no, el archivo quedaba en modo insertar mientras la IA responde).
--- * Respuesta flotante: en modo normal, con pie «q cerrar · y copiar».
function M.ajustar_ui()
  local g = vim.api.nvim_create_augroup("ia_ventanas", { clear = true })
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
          footer = " Enter enviar · Esc cerrar · ↑ seguir la conversación · ↓ nueva · ga modelo ",
          footer_pos = "center",
        })
        if not vim.b[buf].ia_configurado then
          vim.b[buf].ia_configurado = true
          -- Al salir de la caja (enviar o cerrar), siempre a modo normal
          vim.api.nvim_create_autocmd("WinLeave", { buffer = buf, callback = function() vim.cmd.stopinsert() end })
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
        pcall(vim.api.nvim_win_set_config, win, {
          title = " Respuesta de la IA ", title_pos = "center",
          footer = " r responder (sigue el hilo) · y copiar · q / Esc cerrar ", footer_pos = "center",
        })
        vim.wo[win].wrap = true
        vim.keymap.set("n", "<Esc>", "<Cmd>close<CR>", { buffer = buf, nowait = true, desc = "Cerrar la respuesta" })
        -- r: cerrar y abrir la caja ya en modo «seguir la conversación» (como pulsar ↑)
        vim.keymap.set("n", "r", function()
          vim.cmd("close")
          vim.cmd("CodeCompanion")
          vim.defer_fn(function()
            if vim.bo.filetype == "codecompanion_input" then
              vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Up>", true, false, true), "m", false)
            end
          end, 80)
        end, { buffer = buf, nowait = true, desc = "Responder (seguir la conversación)" })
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
