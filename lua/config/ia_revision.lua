-- Revisar parte por parte, en el propio archivo, el cambio que propone un chat de IA
-- antes de que quede escrito. Lo usan los dos chats cuando el código reemplaza texto:
--   CodeCompanion: gp en el chat y <leader>ay en visual (config/ia_aplicar.lua)
--   Copilot:       Ctrl+Enter o Ctrl+y sobre una respuesta (plugins/copilot-chat.lua)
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
---@param opts { buf: integer, win?: integer, antes: string[], despues: string[], rango?: integer[], origen: string, al_terminar?: fun(final: string[]) }
function M.revisar(opts)
  local buf = opts.buf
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

  local function terminar()
    local final = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    if opts.al_terminar then
      pcall(opts.al_terminar, final)
    end
    if vim.deep_equal(final, antes) then
      return avisar("Rechazaste todo: el texto quedó como estaba.", nil, { timeout = 4000 })
    end
    local donde = ""
    if opts.rango then
      local s, e = opts.rango[1], opts.rango[2] + #final - #antes
      donde = e >= s and (" en las líneas %d–%d"):format(s, e) or (" (se borraron las líneas %d–%d)"):format(s, opts.rango[2])
    end
    avisar(("✓ Cambios de %s aplicados%s de %s\nu deshace · :w guarda (aún sin guardar)")
      :format(opts.origen, donde, nombre_de(buf)), nil, { timeout = 6000 })
  end

  local diff_ui = helpers.show_diff({
    bufnr = buf,
    from_lines = antes,
    to_lines = opts.despues,
    diff_id = math.random(10000000),
    inline = true,
    hunk_actions = true,
    banner = require("codecompanion.interactions.inline.ui").build_diff_banner(),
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
        vim.schedule(terminar)
      end,
      on_always_accept = function() end, -- no aplica: aquí no hay un chat que recuerde el permiso
    },
  })
  local n = diff_ui and diff_ui.hunks or 0
  avisar(("Revisa el cambio de %s: %d bloque%s.\n%s"):format(opts.origen, n, n == 1 and "" or "s", AYUDA),
    nil, { timeout = 12000 })
  return diff_ui
end

--- Igual que revisar(), cuando el código nuevo reemplaza solo las líneas s..e del archivo.
---@param opts { buf: integer, win?: integer, s: integer, e: integer, lineas: string[], origen: string, al_terminar?: fun(final: string[]) }
function M.reemplazar(opts)
  local antes = vim.api.nvim_buf_get_lines(opts.buf, 0, -1, false)
  local despues = vim.list_slice(antes, 1, opts.s - 1)
  vim.list_extend(despues, opts.lineas)
  vim.list_extend(despues, antes, opts.e + 1)
  return M.revisar({
    buf = opts.buf, win = opts.win, antes = antes, despues = despues,
    rango = { opts.s, opts.e }, origen = opts.origen, al_terminar = opts.al_terminar,
  })
end

return M
