-- Aceptar cambios de la IA (2026-12-12): Ctrl+Enter acepta, sin preguntas.
-- Si el cambio se pidió con una selección, solo se aplica lo que cae dentro de
-- ella; lo que la IA haya cambiado fuera se descarta en silencio (con un aviso).
-- Se usa en:
--   <leader>k : Copilot (Ctrl+Enter en el chat y en <leader>ke)
--   <leader>a : CodeCompanion (diff en línea y herramientas que editan archivos
--               desde un chat abierto con selección) y Claude Code (<leader>as)
local M = {}

-- true si todo lo que está fuera de las líneas s..e queda igual
function M.dentro(antes, despues, s, e)
  local cola = #antes - e
  if s < 1 or cola < 0 or #despues < (s - 1) + cola then
    return false
  end
  for i = 1, s - 1 do
    if antes[i] ~= despues[i] then
      return false
    end
  end
  for k = 0, cola - 1 do
    if antes[#antes - k] ~= despues[#despues - k] then
      return false
    end
  end
  return true
end

-- Aplica a `antes` solo los cambios de `despues` que caen dentro de las líneas s..e.
-- Devuelve las líneas resultantes y cuántos cambios se descartaron por estar fuera.
function M.recortar(antes, despues, s, e)
  local a = table.concat(antes, "\n") .. "\n"
  local b = table.concat(despues, "\n") .. "\n"
  local partes = vim.diff(a, b, { result_type = "indices", algorithm = "histogram" }) or {}
  local res, pos, descartados = {}, 1, 0
  for _, p in ipairs(partes) do
    local ia, na, ib, nb = p[1], p[2], p[3], p[4]
    -- Con na == 0 (solo agrega), ia es la línea tras la que se inserta
    local adentro = (na > 0 and ia >= s and ia + na - 1 <= e) or (na == 0 and ia >= s - 1 and ia <= e)
    local hasta = na > 0 and ia - 1 or ia
    for i = pos, hasta do
      res[#res + 1] = antes[i]
    end
    pos = hasta + 1
    if adentro then
      for j = ib, ib + nb - 1 do
        res[#res + 1] = despues[j]
      end
    else
      descartados = descartados + 1
      for i = pos, pos + na - 1 do
        res[#res + 1] = antes[i]
      end
    end
    pos = pos + na
  end
  for i = pos, #antes do
    res[#res + 1] = antes[i]
  end
  return res, descartados
end

function M.avisar_descartados(n, s, e, origen)
  if n > 0 then
    vim.notify(("Se aplicó solo lo seleccionado (líneas %d-%d); se ignoraron %d cambio(s) fuera."):format(s, e, n),
      vim.log.levels.INFO, { title = origen })
  end
end

local function lineas(texto)
  local l = vim.split(texto or "", "\n", { plain = true })
  if l[#l] == "" then
    l[#l] = nil
  end
  return l
end

local function mismo_archivo(a, b)
  if not a or not b or a == "" or b == "" then
    return false
  end
  local function norma(p)
    return vim.fs.normalize(vim.fn.fnamemodify(p, ":p")):lower()
  end
  return norma(a) == norma(b)
end

-- CodeCompanion. Ctrl+Enter = «aceptar todo» se fija en su configuración
-- (interactions.shared.keymaps.accept_change); aquí, el límite de la selección.
function M.codecompanion()
  if M._codecompanion then
    return
  end
  M._codecompanion = true
  local origen = "CodeCompanion"
  M._permiso_en_espanol()

  -- Ctrl+Enter acepta todo y Esc rechaza todo. Bloque por bloque (2026-12-14): Ctrl+y
  -- acepta y Ctrl+x rechaza el bloque del cursor; } y { van al siguiente y al anterior,
  -- y u deshace la última decisión. Los de fábrica, ga / gr, no sirven: con LSP, which-key
  -- abre el menú de gai/gao o de grr/gra en vez de ejecutarlos. Se cambian aquí porque en
  -- la configuración la tabla se mezcla con la de fábrica y ga / gr seguirían activos.
  local compartidas = require("codecompanion.config").interactions.shared.keymaps
  compartidas.accept_hunk.modes = { n = "<C-y>" }
  compartidas.reject_hunk.modes = { n = "<C-x>" }

  -- Sugerencias junto al cambio: la línea gris sobre cada bloque decía solo «? for
  -- keymaps». Ahora muestra las teclas, en la versión que quepa en la ventana. El
  -- «[Hunk: 1/3]» del principio lo pone el complemento y no se puede cambiar.
  local inline_ui = require("codecompanion.interactions.inline.ui")
  inline_ui.build_diff_banner = function()
    local ancho = vim.api.nvim_win_get_width(0) - 16 -- descuenta «[Hunk: 1/3] · » y la columna de signos
    for _, texto in ipairs({
      "Ctrl+y aceptar bloque · Ctrl+x rechazar bloque · } { mover · Ctrl+Enter aceptar todo · Esc rechazar todo · ? más",
      "Ctrl+y acepta · Ctrl+x rechaza · } sigue · Ctrl+Enter todo · Esc nada",
      "Ctrl+y acepta · Ctrl+x rechaza · } sigue · ? más",
    }) do
      if vim.fn.strdisplaywidth(texto) <= ancho then
        return texto
      end
    end
    return "Ctrl+y sí · Ctrl+x no · ? más"
  end

  -- Edición en línea con selección: el complemento ya limita el cambio a ella; se
  -- recorta igual por si algo quedara fuera
  local Inline = require("codecompanion.interactions.inline")
  local revisar = Inline.review
  Inline.review = function(self, nuevo)
    local t, ctx = self.target, self.buffer_context
    if ctx and ctx.is_visual and t and t.lines and t.editable then
      local recortado, n = M.recortar(t.lines, nuevo, t.editable.first, t.editable.last)
      M.avisar_descartados(n, t.editable.first, t.editable.last, origen)
      nuevo = recortado
    end
    return revisar(self, nuevo)
  end

  -- Chat abierto con una selección: las herramientas que editan ese archivo
  -- (edit_file, overwrite_file) solo cambian las líneas seleccionadas
  local objetivo = require("codecompanion.interactions.chat.tools.builtin.edit_file.target")
  local revisar_objetivo = objetivo.review
  objetivo.review = function(tools, opts)
    local ctx = tools and tools.chat and tools.chat.buffer_context
    local t = opts and opts.target
    if ctx and ctx.is_visual and t and ctx.start_line and ctx.end_line then
      local s, e = ctx.start_line, ctx.end_line
      local seleccionado = vim.api.nvim_buf_is_valid(ctx.bufnr) and vim.api.nvim_buf_get_name(ctx.bufnr) or nil
      if not ((t.bufnr and t.bufnr == ctx.bufnr) or mismo_archivo(t.path, seleccionado)) then
        vim.notify(("Se ignoró un cambio en %s: solo se modifica la selección."):format(t.display_name or t.path or "?"),
          vim.log.levels.INFO, { title = origen })
        return opts.output_cb({ status = "error", data = ("Not applied: only lines %d-%d of %s (the user's selection) may change.")
          :format(s, e, vim.fs.basename(seleccionado or "")) })
      end
      local antes = lineas(t.content)
      local recortado, n = M.recortar(antes, lineas(opts.content), s, e)
      if n > 0 then
        M.avisar_descartados(n, s, e, origen)
        opts.content = table.concat(recortado, "\n") .. "\n"
        opts.messages = vim.tbl_extend("force", opts.messages or {}, {
          success = (opts.messages and opts.messages.success or "Edited")
            .. (" (only the changes inside lines %d-%d, the user's selection, were applied; the rest were discarded)"):format(s, e),
        })
      end
    end
    return revisar_objetivo(tools, opts)
  end

  -- Ctrl+Enter acepta también en la pregunta de aprobación del chat. Al responderla,
  -- el complemento borra esa tecla del búfer; se devuelve Ctrl+Enter = enviar.
  vim.api.nvim_create_autocmd("User", {
    pattern = "CodeCompanionToolApprovalFinished",
    group = vim.api.nvim_create_augroup("ia_proteccion_enviar", { clear = true }),
    callback = function(ev)
      vim.schedule(function()
        local ok, chat = pcall(function() return require("codecompanion").buf_get_chat(ev.data.bufnr) end)
        if not ok or not chat then
          return
        end
        local enviar = require("codecompanion.interactions.chat.keymaps").send.callback
        local bufs = chat.prompt and chat.prompt.get_bufnrs and chat.prompt:get_bufnrs() or { chat.bufnr }
        for _, b in ipairs(bufs) do
          if vim.api.nvim_buf_is_valid(b) then
            vim.keymap.set("n", "<C-CR>", function() enviar(chat) end, { buffer = b, desc = "Enviar el mensaje" })
          end
        end
      end)
    end,
  })

  -- Las revisiones en línea ponen sus teclas (Ctrl+Enter, Esc…) en el propio archivo y,
  -- al terminar, las borran sin devolver las que había: tras aceptar un cambio, un
  -- archivo de R se quedaba sin el Ctrl+Enter de la consola (2026-12-12). Se guardan
  -- antes de abrir la revisión y se devuelven al cerrarla.
  local ui = require("codecompanion.diff.ui")
  local mostrar = ui.show
  local clase_parcheada = false
  ui.show = function(diff, opts)
    local buf = diff and diff.bufnr
    local previas = buf and vim.api.nvim_buf_is_valid(buf) and M._teclas_del_bufer(buf) or nil
    local diff_ui = mostrar(diff, opts)
    if diff_ui and previas and #previas > 0 and diff_ui.bufnr == buf then
      diff_ui._teclas_previas = previas
    end
    if diff_ui and not clase_parcheada then
      clase_parcheada = true
      local clase = getmetatable(diff_ui)
      local cerrar = clase.close
      clase.close = function(self, ...)
        local r = cerrar(self, ...)
        local guardadas = self._teclas_previas
        if guardadas then
          self._teclas_previas = nil
          -- El complemento borra sus teclas justo después de close: se devuelven luego
          vim.schedule(function() M._devolver_teclas(self.bufnr, guardadas) end)
        end
        return r
      end
    end
    return diff_ui
  end
end

-- Teclas propias del búfer que una revisión de CodeCompanion taparía
-- Aviso de permiso de CodeCompanion («Approval Required … `<C-CR>` - Accept»), cuando la
-- IA quiere usar una herramienta (editar, crear archivos, correr comandos): en español
-- y con nombres de teclas legibles. Las etiquetas se cambian en su módulo antes de que
-- otros las copien; el texto armado se traduce al escribirse en el chat.
local etiquetas = {
  view = "Ver qué quiere hacer", always_accept = "Permitir siempre en este chat",
  accept = "Permitir esta vez", reject = "No permitir", reject_always = "No permitir nunca",
  cancel = "Cancelar todo lo pendiente",
}
local nombres_de_teclas = { ["<C-CR>"] = "Ctrl+Enter", ["<Esc>"] = "Esc", ["<CR>"] = "Enter" }

function M._traducir_permiso(texto)
  if type(texto) ~= "string" then
    return texto
  end
  if texto:find("Please select an option:", 1, true) then
    texto = texto:gsub("\n%- `([^`\n]+)` %- ", function(tecla)
      return "\n- `" .. (nombres_de_teclas[tecla] or tecla) .. "` → "
    end)
    texto = texto:gsub("%*%*Approval Required%*%*", "**La IA pide permiso**")
      :gsub("Please select an option:", "Elige con una tecla (con el cursor en el chat):")
  end
  return (texto:gsub("^([^\n]*)You selected: ", "%1Elegiste: "))
end

function M._permiso_en_espanol()
  local labels = require("codecompanion.interactions.chat.tools.labels")
  for clave, texto in pairs(etiquetas) do
    labels[clave] = texto
  end
  local aviso = require("codecompanion.interactions.chat.helpers.approval_prompt")
  local pedir = aviso.request
  aviso.request = function(chat, opts)
    if chat and not chat._permiso_traducido then
      chat._permiso_traducido = true
      local escribir = chat.add_buf_message
      chat.add_buf_message = function(self, datos, ...)
        if type(datos) == "table" then
          datos.content = M._traducir_permiso(datos.content)
        end
        return escribir(self, datos, ...)
      end
    end
    return pedir(chat, opts)
  end
end

function M._teclas_del_bufer(buf)
  local previas = {}
  for _, mapa in pairs(require("codecompanion.config").interactions.shared.keymaps or {}) do
    for modo, lhs in pairs(type(mapa) == "table" and mapa.modes or {}) do
      if type(lhs) == "string" then
        local d = vim.api.nvim_buf_call(buf, function() return vim.fn.maparg(lhs, modo, false, true) end)
        if d.buffer == 1 then
          previas[#previas + 1] = { modo = modo, lhs = lhs, d = d }
        end
      end
    end
  end
  return previas
end

function M._devolver_teclas(buf, previas)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  for _, p in ipairs(previas) do
    local d = p.d
    pcall(vim.keymap.set, p.modo, p.lhs, d.callback or d.rhs, {
      buffer = buf,
      desc = d.desc,
      expr = d.expr == 1,
      silent = d.silent == 1,
      nowait = d.nowait == 1,
      remap = d.noremap ~= 1,
    })
  end
end

-- Claude Code: si se le envió una selección con <leader>as, al aceptar (Ctrl+Enter,
-- <leader>aa o :w) solo se guarda lo que cambia dentro de ella
function M.claudecode()
  if M._claudecode then
    return
  end
  M._claudecode = true
  local diff = require("claudecode.diff")
  local guardar = diff._resolve_diff_as_saved
  diff._resolve_diff_as_saved = function(tab_name, buffer_id)
    local datos = diff._get_active_diffs()[tab_name]
    local sel = M.claude_seleccion
    if not (datos and datos.status == "pending" and not datos.is_new_file and sel
      and mismo_archivo(sel.ruta, datos.old_file_path) and vim.fn.filereadable(datos.old_file_path) == 1) then
      return guardar(tab_name, buffer_id)
    end
    local inline = require("claudecode.diff_inline")
    local nuevo = datos.layout == "unified" and inline.extract_new_content(datos.lines, datos.line_types)
      or table.concat(vim.api.nvim_buf_get_lines(buffer_id, 0, -1, false), "\n")
    local recortado, n = M.recortar(vim.fn.readfile(datos.old_file_path), lineas(nuevo), sel.s, sel.e)
    if n == 0 then
      return guardar(tab_name, buffer_id)
    end
    M.avisar_descartados(n, sel.s, sel.e, "Claude Code")
    if datos.layout == "unified" then
      -- Lo que se devuelve a Claude sale de extract_new_content: se sustituye solo en esta llamada
      local extraer = inline.extract_new_content
      inline.extract_new_content = function() return table.concat(recortado, "\n") end
      local ok, err = pcall(guardar, tab_name, buffer_id)
      inline.extract_new_content = extraer
      if not ok then
        error(err)
      end
    else
      vim.api.nvim_buf_set_lines(buffer_id, 0, -1, false, recortado)
      return guardar(tab_name, buffer_id)
    end
  end
end

-- <leader>as con selección: se recuerda para limitar los cambios de Claude en ese archivo
function M.recordar_seleccion_claude()
  local s, e = vim.fn.line("v"), vim.fn.line(".")
  M.claude_seleccion = { ruta = vim.api.nvim_buf_get_name(0), s = math.min(s, e), e = math.max(s, e) }
end

return M
