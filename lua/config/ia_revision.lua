-- Revisar parte por parte, en el propio archivo, el cambio que propone un chat de IA
-- antes de que quede escrito. Lo usan los dos chats, tanto si el código reemplaza una
-- selección como si se inserta debajo del cursor (esto último, desde el 2026-12-21):
--   CodeCompanion: Ctrl+y, Ctrl+Enter o gp en el chat, y <leader>ay (config/ia_aplicar.lua)
--   Copilot:       Ctrl+y o Ctrl+Enter en el chat (plugins/copilot-chat.lua)
--
-- Es la misma revisión de «Editar con IA» (<leader>ae), con las mismas teclas:
--   Ctrl+y acepta el bloque del cursor · Ctrl+x lo rechaza · } { siguiente y anterior
--   u deshace la última decisión · Ctrl+Enter acepta todo · Esc rechaza todo · ? teclas
-- Las teclas y la línea de ayuda sobre cada bloque se fijan en config/ia_proteccion.lua.
-- Quien llama arma «después» cambiando solo la selección, así que aceptar todo no toca
-- nada fuera de ella.

local M = {}

local AYUDA = "Ctrl+y acepta el bloque · Ctrl+x lo rechaza · } { siguiente o anterior · u deshace\n"
  .. "Ctrl+Enter acepta todo · Esc rechaza todo · ? todas las teclas"

local activas = {} -- revisión abierta en cada búfer, para no montar otra encima

local function avisar(msg, nivel, extra)
  vim.notify(msg, nivel or vim.log.levels.INFO,
    vim.tbl_extend("force", { title = "IA", id = "ia_revision" }, extra or {}))
end

local function nombre_de(buf)
  local n = vim.api.nvim_buf_get_name(buf)
  return n == "" and "[sin nombre]" or vim.fs.basename(n)
end

-- Ventana que muestra el archivo: la indicada, otra que ya lo muestre o una nueva
local function enfocar(buf, win)
  if not (win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == buf) then
    win = nil
    for _, w in ipairs(vim.fn.win_findbuf(buf)) do
      if vim.api.nvim_win_get_config(w).relative == "" then
        win = w
        break
      end
    end
  end
  if win then
    vim.api.nvim_set_current_win(win)
  else
    vim.cmd("sbuffer " .. buf)
  end
end

--- Muestra el cambio en el archivo y deja que lo aceptes o rechaces por bloques.
--- `volver` es el atajo que reabre el chat, para seguir con el bloque siguiente.
--- Para las sugerencias (config/ia_sugerencias.lua): `banner` y `aviso` cambian la ayuda, `activar`
--- cambia lo que hace Ctrl+Enter y `al_cerrar` reemplaza el aviso final.
---@param opts { buf: integer, win?: integer, antes: string[], despues: string[], rango?: integer[], origen: string, volver?: string, al_terminar?: fun(final: string[]), banner?: fun(): string?, aviso?: string, activar?: fun(), al_cerrar?: fun(descartado: boolean, cambio: boolean) }
function M.revisar(opts)
  local buf = opts.buf
  -- Con una revisión sin terminar, el archivo tiene escrito texto que aún no aceptas
  if activas[buf] and not activas[buf].resolved then
    enfocar(buf, opts.win)
    return avisar("Termina primero la revisión abierta en " .. nombre_de(buf) .. ".\n" .. AYUDA, vim.log.levels.WARN)
  end
  activas[buf] = nil
  if vim.deep_equal(opts.antes, opts.despues) then
    return avisar("La respuesta no cambia nada del texto: no hay nada que revisar.", vim.log.levels.WARN)
  end
  if not vim.bo[buf].modifiable then
    return avisar(nombre_de(buf) .. " no se puede modificar.", vim.log.levels.ERROR)
  end
  -- La revisión usa la de CodeCompanion; desde Copilot puede no estar cargado aún
  local cargado = pcall(function() require("lazy").load({ plugins = { "codecompanion.nvim" } }) end)
  local ok_helpers, helpers = pcall(require, "codecompanion.helpers")
  if not (cargado and ok_helpers) then
    return avisar("No se pudo abrir la revisión (falta CodeCompanion): no se cambió nada.", vim.log.levels.ERROR)
  end

  enfocar(buf, opts.win)
  local antes = opts.antes

  -- Al cerrar la revisión, CodeCompanion borra sus teclas del archivo, y con ellas las tuyas (en R
  -- y Quarto, Ctrl+Enter ejecuta código): se guardan y se devuelven
  local mias = {}
  vim.api.nvim_buf_call(buf, function()
    for _, k in pairs(require("codecompanion.config").interactions.shared.keymaps) do
      for modo, tecla in pairs(k.modes) do
        local m = type(tecla) == "string" and vim.fn.maparg(tecla, modo, false, true) or {}
        if m.buffer == 1 then mias[#mias + 1] = m end
      end
    end
  end)
  local function devolver_teclas()
    if vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_call(buf, function()
        for _, m in ipairs(mias) do pcall(vim.fn.mapset, m) end
      end)
    end
  end

  local function terminar(descartado)
    devolver_teclas()
    local final = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    if opts.al_terminar then
      pcall(opts.al_terminar, final)
    end
    if opts.al_cerrar then
      return opts.al_cerrar(descartado == true, not vim.deep_equal(final, antes))
    end
    if vim.deep_equal(final, antes) then
      return avisar("Rechazaste todo: el texto quedó como estaba.", nil, { timeout = 4000 })
    end
    local donde = ""
    if opts.rango then
      local s, e = opts.rango[1], opts.rango[2] + #final - #antes
      donde = e >= s and (" en las líneas %d–%d"):format(s, e) or (" (se borraron las líneas %d–%d)"):format(s, opts.rango[2])
    end
    local seguir = opts.volver and ("\n" .. opts.volver .. " vuelve al chat por otro bloque") or ""
    avisar(("✓ Cambios de %s aplicados%s de %s\nu deshace · :w guarda (aún sin guardar)%s")
      :format(opts.origen, donde, nombre_de(buf), seguir), nil, { timeout = 6000 })
  end

  local diff_ui = helpers.show_diff({
    bufnr = buf,
    from_lines = antes,
    to_lines = opts.despues,
    diff_id = math.random(10000000),
    inline = true,
    hunk_actions = true,
    banner = opts.banner and opts.banner() or require("codecompanion.interactions.inline.ui").build_diff_banner(),
    -- terminar() va después de que CodeCompanion cierre la revisión: al cerrarla reescribe
    -- el archivo, y eso invalidaba la marca de la selección que se pone al terminar
    keymaps = {
      on_accept = function(d)
        d:remove_inline_marks()
        vim.schedule(terminar)
      end,
      -- Esc: se quitan los bloques pendientes y se conservan los que ya aceptaste
      on_reject = function(d)
        d:remove_inline_marks()
        vim.api.nvim_buf_set_lines(buf, 0, -1, false, d.diff.from.lines)
        vim.schedule(function() terminar(true) end)
      end,
      on_always_accept = function() end, -- no aplica: aquí no hay un chat que recuerde el permiso
    },
  })
  activas[buf] = diff_ui
  if diff_ui and opts.activar then
    vim.keymap.set("n", "<C-CR>", function()
      if diff_ui:warn_if_edited() then
        return
      end
      -- Se cierra como con Esc (conserva lo ya aceptado) y se abre la revisión con todas
      diff_ui.keymaps.on_reject = function(d)
        d:remove_inline_marks()
        vim.api.nvim_buf_set_lines(buf, 0, -1, false, d.diff.from.lines)
        vim.schedule(function()
          devolver_teclas()
          opts.activar()
        end)
      end
      require("codecompanion.diff.keymaps").reject_change.callback(diff_ui)
    end, { buffer = buf, nowait = true, desc = "Mostrar todas las sugerencias" })
  end
  local n = diff_ui and diff_ui.hunks or 0
  avisar(opts.aviso or ("Revisa el cambio de %s: %d bloque%s.\n%s"):format(opts.origen, n, n == 1 and "" or "s", AYUDA),
    nil, { timeout = 12000 })
  return diff_ui
end

--- Igual que revisar(), cuando el código nuevo reemplaza solo las líneas s..e del archivo.
---@param opts { buf: integer, win?: integer, s: integer, e: integer, lineas: string[], origen: string, volver?: string, al_terminar?: fun(final: string[]) }
function M.reemplazar(opts)
  local antes = vim.api.nvim_buf_get_lines(opts.buf, 0, -1, false)
  local despues = vim.list_slice(antes, 1, opts.s - 1)
  vim.list_extend(despues, opts.lineas)
  vim.list_extend(despues, antes, opts.e + 1)
  return M.revisar({
    buf = opts.buf, win = opts.win, antes = antes, despues = despues,
    rango = { opts.s, opts.e }, origen = opts.origen, volver = opts.volver, al_terminar = opts.al_terminar,
  })
end

--- Igual que revisar(), cuando el código nuevo se inserta debajo de la línea `fila` sin
--- borrar nada. Al aceptarlo, el cursor queda en su última línea: el bloque siguiente que
--- traigas del chat entra a continuación, en orden.
---@param opts { buf: integer, win?: integer, fila: integer, lineas: string[], origen: string, volver?: string }
function M.insertar(opts)
  local total_antes = vim.api.nvim_buf_line_count(opts.buf)
  return M.reemplazar({
    buf = opts.buf, win = opts.win, s = opts.fila + 1, e = opts.fila, lineas = opts.lineas,
    origen = opts.origen, volver = opts.volver,
    al_terminar = function(final)
      local ultima = opts.fila + #final - total_antes
      local win = vim.fn.bufwinid(opts.buf)
      if ultima > opts.fila and win ~= -1 then
        vim.api.nvim_win_set_cursor(win, { ultima, 0 })
      end
    end,
  })
end

--- ¿El código nuevo es una versión de algo que ya está en el archivo (con comentarios, corregido…)?
--- Devuelve las líneas s, e que reescribe, o nil si es código nuevo. Sin esto, al pedir «comenta
--- este archivo» la respuesta se insertaba debajo del cursor y todo quedaba duplicado (2026-12-21).
--- Cuenta las líneas de código iguales, sin mirar comentarios, vacías ni las de solo signos.
--- `cortado`: a la respuesta le falta el final; no se tocan las líneas a las que no llegó.
--- `viejas`: solo estas líneas, en vez de todo el archivo (un bloque de Quarto, p. ej.).
function M.lineas_que_reescribe(buf, nuevas, cortado, viejas)
  viejas = viejas or vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local function cuenta(l)
    local t = vim.trim(l)
    return #t:gsub("[^%w]", "") >= 4 and not (t:match("^#") or t:match("^%-%-") or t:match("^//") or t:match("^%%"))
  end
  local comparar = (vim.text and vim.text.diff) or vim.diff
  local ok, distintas = pcall(comparar, table.concat(viejas, "\n") .. "\n", table.concat(nuevas, "\n") .. "\n",
    { result_type = "indices", ignore_whitespace = true, algorithm = "histogram" })
  if not ok then
    return nil
  end
  local cambiada, nueva = {}, {}
  for _, h in ipairs(distintas) do
    for i = h[1], h[1] + h[2] - 1 do cambiada[i] = true end
    for i = h[3], h[3] + h[4] - 1 do nueva[i] = true end
  end
  local s, e, iguales = nil, nil, 0
  for i, l in ipairs(viejas) do
    if not cambiada[i] and cuenta(l) then
      s, e, iguales = s or i, i, iguales + 1
    end
  end
  if iguales < 3 then
    return nil
  end
  local en_rango, en_nuevas = 0, 0
  for i = s, e do en_rango = en_rango + (cuenta(viejas[i]) and 1 or 0) end
  for _, l in ipairs(nuevas) do en_nuevas = en_nuevas + (cuenta(l) and 1 or 0) end
  if iguales / en_rango < 0.6 or iguales / en_nuevas < 0.5 then
    return nil
  end
  -- Los bordes: líneas del archivo que solo son vacías o comentarios, o que la respuesta cambió
  local function primera_igual(desde, hasta, paso)
    for i = desde, hasta, paso do
      if not nueva[i] and cuenta(nuevas[i]) then return i end
    end
  end
  local antes = primera_igual(1, #nuevas, 1) or 1
  local despues = primera_igual(#nuevas, 1, -1) or #nuevas
  local function hay_codigo(desde, hasta)
    for i = desde, hasta do
      if cuenta(nuevas[i]) then return true end
    end
    return false
  end
  if s <= 4 and (hay_codigo(1, antes - 1) or not vim.iter(vim.list_slice(viejas, 1, s - 1)):any(cuenta)) then
    s = 1
  end
  if not cortado and #viejas - e <= 3
    and (hay_codigo(despues + 1, #nuevas) or not vim.iter(vim.list_slice(viejas, e + 1)):any(cuenta)) then
    e = #viejas
  end
  return s, e, despues
end

return M
