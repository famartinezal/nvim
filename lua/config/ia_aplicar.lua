-- Pasar el código de la respuesta del chat de IA al archivo, sin guardarlo ni usar el
-- portapapeles. Antes eran 5 pasos (Esc, cursor en el bloque, gy, volver, "+p).
--
-- Dentro del chat (CodeCompanion), con el cursor en un bloque de código:
--   gp  pasa el bloque al archivo: si enviaste una selección al chat, abre la REVISIÓN
--       parte por parte de esas líneas (Ctrl+y acepta un bloque, Ctrl+Enter todo, Esc
--       nada; config/ia_revision.lua) y no toca nada fuera de ellas. Sin selección, lo
--       inserta debajo del cursor. Cierra el chat.
--   gP  lo inserta siempre debajo del cursor (ignora la selección enviada).
-- Desde el archivo, sin abrir el chat:
--   <leader>ay  pega aquí el último bloque del chat (en visual, revisa el reemplazo de lo seleccionado).
--
-- Ayudas visuales: el bloque bajo el cursor muestra a la derecha qué hará gp, el pie del
-- chat lista las teclas, y al terminar el texto nuevo se resalta y un aviso dice qué cambió.
-- El archivo queda modificado pero sin guardar: `u` deshace, `:w` guarda.

local M = {}

local ns_pista = vim.api.nvim_create_namespace("ia_aplicar_pista")
local ns_marca = vim.api.nvim_create_namespace("ia_aplicar_marca")
local ns_flash = vim.api.nvim_create_namespace("ia_aplicar_flash")

local origen = nil -- último archivo normal que visitaste: { win, buf }
local seleccion = nil -- selección enviada al chat: { buf, id } (se mueve si editas el archivo)

local function avisar(msg, nivel, extra)
  vim.notify(msg, nivel or vim.log.levels.INFO,
    vim.tbl_extend("force", { title = "IA", id = "ia_aplicar" }, extra or {}))
end

local function es_archivo(win)
  if not (win and vim.api.nvim_win_is_valid(win)) then
    return false
  end
  if vim.api.nvim_win_get_config(win).relative ~= "" then
    return false
  end
  return vim.bo[vim.api.nvim_win_get_buf(win)].buftype == ""
end

local function nombre_de(buf)
  local n = vim.api.nvim_buf_get_name(buf)
  return n == "" and "[sin nombre]" or vim.fs.basename(n)
end

--- Recuerda la selección que se envía al chat. Es una marca que se mueve con el texto,
--- así que sigue bien aunque agregues o quites líneas arriba antes de aplicar.
function M.recordar_seleccion(buf, desde, hasta)
  M.olvidar_seleccion()
  local ultima = vim.api.nvim_buf_get_lines(buf, hasta - 1, hasta, false)[1] or ""
  local ok, id = pcall(vim.api.nvim_buf_set_extmark, buf, ns_marca, desde - 1, 0, {
    end_row = hasta - 1, end_col = #ultima, strict = false, invalidate = true,
  })
  if ok then
    seleccion = { buf = buf, id = id }
  end
end

function M.olvidar_seleccion()
  if seleccion and vim.api.nvim_buf_is_valid(seleccion.buf) then
    pcall(vim.api.nvim_buf_del_extmark, seleccion.buf, ns_marca, seleccion.id)
  end
  seleccion = nil
end

--- Líneas (1-based) que cubre la selección guardada, o nil si ya no existe.
local function rango_guardado()
  if not (seleccion and vim.api.nvim_buf_is_valid(seleccion.buf)) then
    return nil
  end
  local m = vim.api.nvim_buf_get_extmark_by_id(seleccion.buf, ns_marca, seleccion.id, { details = true })
  if not m or #m == 0 or (m[3] and m[3].invalid) then
    return nil
  end
  local ini, fin = m[1] + 1, (m[3].end_row or m[1]) + 1
  fin = math.min(fin, vim.api.nvim_buf_line_count(seleccion.buf))
  return seleccion.buf, ini, math.max(ini, fin)
end

--- Bloques de código (```…```) de un búfer, con sus líneas.
local function bloques(buf)
  local lineas = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local res, abierto = {}, nil
  for i, l in ipairs(lineas) do
    local cerca, resto = l:match("^%s*(`+)(.*)$")
    if cerca and #cerca >= 3 and not resto:find("`", 1, true) then
      if not abierto then
        abierto = { ini = i, n = #cerca }
      elseif #cerca >= abierto.n and vim.trim(resto) == "" then
        abierto.fin = i
        abierto.lineas = vim.list_slice(lineas, abierto.ini + 1, i - 1)
        res[#res + 1] = abierto
        abierto = nil
      end
    end
  end
  return res
end

--- Bloque bajo el cursor; si el cursor no está en uno, el último del chat.
local function bloque(buf, fila, solo_cursor)
  local todos = bloques(buf)
  for _, b in ipairs(todos) do
    if fila and fila >= b.ini and fila <= b.fin then
      return b, true
    end
  end
  if solo_cursor then
    return nil
  end
  return todos[#todos], false
end

--- Dónde caería el bloque. `forzar_insertar` ignora la selección enviada al chat.
--- Devuelve { buf, win, modo = "reemplazar"|"insertar", s, e | fila, texto }.
local function destino(forzar_insertar)
  if not forzar_insertar then
    local buf, s, e = rango_guardado()
    if buf then
      return {
        buf = buf, modo = "reemplazar", s = s, e = e,
        win = origen and origen.buf == buf and origen.win or nil,
        texto = ("revisar parte por parte las líneas %d–%d de %s"):format(s, e, nombre_de(buf)),
      }
    end
  end
  if origen and vim.api.nvim_buf_is_valid(origen.buf) then
    -- Su ventana, o cualquier otra que muestre ese archivo; sin ninguna, al final
    local win = origen.win
    if not (es_archivo(win) and vim.api.nvim_win_get_buf(win) == origen.buf) then
      win = nil
      for _, w in ipairs(vim.fn.win_findbuf(origen.buf)) do
        if es_archivo(w) then
          win = w
          break
        end
      end
    end
    local fila = win and vim.api.nvim_win_get_cursor(win)[1] or vim.api.nvim_buf_line_count(origen.buf)
    return {
      buf = origen.buf, win = win, modo = "insertar", fila = fila,
      texto = ("se inserta debajo de la línea %d de %s"):format(fila, nombre_de(origen.buf)),
    }
  end
  return nil
end

local function ocultar_chat(chat_buf)
  local ok, chat = pcall(function() return require("codecompanion").buf_get_chat(chat_buf) end)
  if ok and chat and chat.ui and chat.ui.hide then
    if pcall(chat.ui.hide, chat.ui) then
      return
    end
  end
  for _, w in ipairs(vim.fn.win_findbuf(chat_buf)) do
    if vim.api.nvim_win_get_config(w).relative ~= "" then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
end

--- Reemplazar la selección: se revisa parte por parte en el archivo (config/ia_revision.lua)
--- y solo cambia lo que apruebes, dentro de las líneas seleccionadas.
local function revisar_reemplazo(d, lineas)
  local total_antes = vim.api.nvim_buf_line_count(d.buf)
  require("config.ia_revision").reemplazar({
    buf = d.buf, win = d.win, s = d.s, e = d.e, lineas = lineas, origen = "CodeCompanion",
    al_terminar = function(final)
      -- La selección pasa a cubrir el texto que quedó, para aplicar otra respuesta encima.
      -- Solo cambió lo de adentro, así que su final se corre lo mismo que el archivo.
      local fin = d.e + #final - total_antes
      if fin >= d.s then
        M.recordar_seleccion(d.buf, d.s, fin)
      else
        M.olvidar_seleccion()
      end
    end,
  })
end

--- Escribe las líneas en el destino, deja el cursor ahí y resalta lo nuevo un par de segundos.
local function escribir(d, lineas, ir_al_archivo)
  if not vim.bo[d.buf].modifiable then
    return avisar(("%s no se puede modificar."):format(nombre_de(d.buf)), vim.log.levels.ERROR)
  end
  if d.modo == "reemplazar" then
    return revisar_reemplazo(d, lineas)
  end
  vim.api.nvim_buf_set_lines(d.buf, d.fila, d.fila, false, lineas)
  local ini, fin = d.fila + 1, d.fila + math.max(#lineas, 1)

  local win = d.win
  if ir_al_archivo then
    if not (win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == d.buf) then
      win = vim.fn.win_findbuf(d.buf)[1]
    end
    if not win then
      vim.cmd("sbuffer " .. d.buf)
      win = vim.api.nvim_get_current_win()
    end
    vim.api.nvim_set_current_win(win)
  end
  if win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == d.buf then
    vim.api.nvim_win_set_cursor(win, { ini, 0 })
    vim.api.nvim_win_call(win, function() vim.cmd("normal! zz") end)
  end
  pcall(vim.hl.range, d.buf, ns_flash, "DiffAdd", { ini - 1, 0 }, { fin - 1, -1 },
    { regtype = "V", inclusive = true, timeout = 2500 })

  local que = d.modo == "reemplazar"
      and ("reemplazó las líneas %d–%d"):format(d.s, d.e)
      or ("se insertó debajo de la línea %d"):format(d.fila)
  avisar(("✓ Código de la IA: %s de %s\nQuedó en las líneas %d–%d · u deshace · :w guarda (aún sin guardar)")
    :format(que, nombre_de(d.buf), ini, fin), nil, { timeout = 6000 })
end

--- Desde el chat: pasa el bloque bajo el cursor (o el último) al archivo.
function M.aplicar(forzar_insertar)
  local chat_buf = vim.api.nvim_get_current_buf()
  local fila = vim.api.nvim_win_get_cursor(0)[1]
  local b = bloque(chat_buf, fila)
  if not b then
    return avisar("Este chat aún no tiene ningún bloque de código.", vim.log.levels.WARN)
  end
  local d = destino(forzar_insertar)
  if not d then
    return avisar("No sé a qué archivo pasarlo: abre uno, ponte donde quieras el código y vuelve al chat.",
      vim.log.levels.WARN)
  end
  ocultar_chat(chat_buf)
  escribir(d, b.lineas, true)
end

--- Desde el archivo, sin abrir el chat: pega el último bloque del último chat.
--- En visual reemplaza lo seleccionado; en normal lo inserta debajo del cursor.
function M.pegar_ultimo(visual)
  local ok, chat = pcall(function() return require("codecompanion").last_chat() end)
  if not (ok and chat and chat.bufnr and vim.api.nvim_buf_is_valid(chat.bufnr)) then
    return avisar("Aún no hay ningún chat con código. Abre uno con <leader>aq.", vim.log.levels.WARN)
  end
  local b = bloque(chat.bufnr, nil)
  if not b then
    return avisar("El último chat no tiene ningún bloque de código.", vim.log.levels.WARN)
  end
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_get_current_buf()
  local d
  if visual then
    local s, e = vim.fn.line("v"), vim.fn.line(".")
    if s > e then s, e = e, s end
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
    d = { buf = buf, win = win, modo = "reemplazar", s = s, e = e }
  else
    d = { buf = buf, win = win, modo = "insertar", fila = vim.api.nvim_win_get_cursor(win)[1] }
  end
  escribir(d, b.lineas, false)
end

--- Pista a la derecha de la línea ``` del bloque bajo el cursor: qué hará gp.
local function pista(buf)
  vim.api.nvim_buf_clear_namespace(buf, ns_pista, 0, -1)
  local win = vim.fn.bufwinid(buf)
  if win == -1 or vim.api.nvim_get_current_buf() ~= buf then
    return
  end
  local b = bloque(buf, vim.api.nvim_win_get_cursor(win)[1], true)
  if not b then
    return
  end
  local d = destino(false)
  local texto = d and ("gp → " .. d.texto .. " · gP insertar debajo · gy copiar")
      or "gp → abre antes un archivo · gy copiar"
  vim.api.nvim_buf_set_extmark(buf, ns_pista, b.ini - 1, 0, {
    virt_text = { { " " .. texto .. " ", "DiagnosticVirtualTextHint" } },
    virt_text_pos = "right_align", hl_mode = "combine",
  })
end

local PIE = " gp revisar en el archivo · gP insertar debajo · gy copiar · ? atajos "

--- Registra todo. Se llama una vez desde el arranque (init de CodeCompanion).
function M.setup()
  local g = vim.api.nvim_create_augroup("ia_aplicar", { clear = true })

  -- Último archivo normal visitado: es adonde va el código
  local function recordar()
    local win = vim.api.nvim_get_current_win()
    if es_archivo(win) then
      origen = { win = win, buf = vim.api.nvim_win_get_buf(win) }
    end
  end
  vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter" }, { group = g, callback = recordar })
  recordar()

  vim.api.nvim_create_autocmd("FileType", {
    group = g, pattern = "codecompanion",
    callback = function(ev)
      local function mapa(lhs, forzar, desc)
        vim.keymap.set("n", lhs, function() M.aplicar(forzar) end,
          { buffer = ev.buf, silent = true, nowait = true, desc = desc })
      end
      mapa("gp", false, "📋 Llevar el código al archivo (con selección: revisar parte por parte)")
      mapa("gP", true, "📋 Insertar el código debajo del cursor del archivo")
      vim.api.nvim_create_autocmd({ "CursorMoved", "BufEnter" }, {
        group = g, buffer = ev.buf, callback = function() pista(ev.buf) end,
      })
    end,
  })

  -- La caja «Editar con IA» (<leader>ae) solo manda texto: CodeCompanion no adjunta imágenes
  -- en la edición en línea. Sin esto, <leader>ii (img-clip) escribía una ruta que la IA no
  -- puede abrir. Mejor decir cómo hacerlo en el chat.
  vim.api.nvim_create_autocmd("FileType", {
    group = g, pattern = "codecompanion_input",
    callback = function(ev)
      vim.keymap.set("n", "<leader>ii", function()
        avisar("«Editar con IA» no admite imágenes.\nUsa el chat: selecciona el código, <leader>aq y luego <leader>ii.\n"
          .. "Cuando responda, gp pasa el código al archivo.", vim.log.levels.WARN, { timeout = 8000 })
      end, { buffer = ev.buf, desc = "Imágenes: no se admiten aquí (usa el chat <leader>aq)" })
    end,
  })

  -- Pie con las teclas, en cada ventana flotante de chat. Se pone al abrir la ventana, al
  -- reconocer el tipo de archivo y al abrir el chat (según el orden, alguno llega tarde).
  local function poner_pie(buf)
    if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].filetype ~= "codecompanion" then
      return
    end
    for _, win in ipairs(vim.fn.win_findbuf(buf)) do
      if vim.api.nvim_win_get_config(win).relative ~= "" then
        pcall(vim.api.nvim_win_set_config, win, { footer = PIE, footer_pos = "center" })
      end
    end
  end
  vim.api.nvim_create_autocmd({ "BufWinEnter", "FileType" }, {
    group = g,
    callback = function(ev)
      poner_pie(ev.buf)
      vim.schedule(function() poner_pie(ev.buf) end)
    end,
  })
  vim.api.nvim_create_autocmd("User", {
    group = g, pattern = { "CodeCompanionChatOpened", "CodeCompanionChatCreated" },
    callback = function(ev)
      local buf = ev.data and ev.data.bufnr
      if buf then
        vim.schedule(function() poner_pie(buf) end)
      end
    end,
  })

  vim.keymap.set("n", "<leader>ay", function() M.pegar_ultimo(false) end,
    { desc = "📋 Pegar aquí el último código del chat (debajo del cursor)" })
  vim.keymap.set("x", "<leader>ay", function() M.pegar_ultimo(true) end,
    { desc = "📋 Reemplazar lo seleccionado con el último código del chat (revisar parte por parte)" })
end

return M
