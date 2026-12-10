-- Generación contextual de código con CopilotChat para archivos, Quarto y cuadernos.
local M = {}

local function avisar(texto, nivel)
  vim.notify(texto, nivel or vim.log.levels.INFO, { title = "Copilot · código" })
end

-- Caja para escribir la petición: varias líneas con ajuste, crece con el texto (hasta 10 filas).
-- vim.ui.input daba una sola línea de 60 columnas sin ajuste: el texto largo se corría de lado.
-- Ctrl+Enter envía (la misma orden en todos los complementos de IA) · Enter nueva línea ·
-- Esc pasa a modo normal y un segundo Esc (o q) cancela.
local function caja(titulo, al_enviar, verbo)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.b[buf].completion = false -- sin menú de autocompletado mientras escribes
  local ancho = math.min(vim.o.columns - 4, math.max(60, math.min(100, math.floor(vim.o.columns * 0.6))))
  -- El pie debe caber en el borde: si no cabe el largo, va el corto
  local verbo_txt = verbo or "generar"
  local pie = " Ctrl+Enter " .. verbo_txt .. " · Enter nueva línea · Esc Esc cancelar "
  if vim.fn.strdisplaywidth(pie) > ancho - 2 then pie = " Ctrl+Enter " .. verbo_txt .. " · Esc Esc cancelar " end
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor", width = ancho, height = 2,
    row = math.floor(vim.o.lines * 0.25), col = math.floor((vim.o.columns - ancho) / 2),
    border = "rounded", style = "minimal",
    title = " " .. titulo .. " ", title_pos = "center",
    footer = pie, footer_pos = "center",
  })
  vim.wo[win].wrap = true
  vim.wo[win].linebreak = true

  -- Crece con el texto según las filas reales en pantalla (con ajuste por palabras), hasta 10
  local function ajustar()
    if not vim.api.nvim_win_is_valid(win) then return end
    local filas = vim.api.nvim_win_text_height(win, {}).all
    vim.api.nvim_win_set_config(win, { height = math.max(2, math.min(10, filas)) })
  end
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, { buffer = buf, callback = ajustar })

  local function cerrar()
    vim.cmd.stopinsert()
    if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
  end
  local function enviar()
    local texto = vim.trim(table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n"))
    cerrar()
    if texto ~= "" then vim.schedule(function() al_enviar(texto) end) end
  end
  local o = { buffer = buf, nowait = true }
  vim.keymap.set({ "i", "n" }, "<C-CR>", enviar, o)
  vim.keymap.set("n", "<Esc>", cerrar, o)
  vim.keymap.set("n", "q", cerrar, o)
  -- Esc en modo insertar solo pasa a modo normal (no se pierde lo escrito); el segundo Esc cancela
  vim.api.nvim_create_autocmd("WinLeave", { buffer = buf, once = true, callback = vim.schedule_wrap(cerrar) })
  vim.cmd.startinsert()
  return buf, win
end
M._caja = caja

-- Aviso que se queda mientras Copilot trabaja y cuenta los segundos.
local function progreso()
  local inicio, timer = vim.uv.now(), vim.uv.new_timer()
  local terminar
  -- En modo headless, si la petición falla CopilotChat solo lo escribe en su registro y no
  -- llama de vuelta: se vigila lo nuevo del registro para avisar el error.
  local registro = require("CopilotChat.config").log_path
  local leido = (vim.uv.fs_stat(registro) or { size = 0 }).size
  local function error_nuevo()
    local st = vim.uv.fs_stat(registro)
    if not st or st.size <= leido then return end
    local fd = io.open(registro, "rb")
    if not fd then return end
    fd:seek("set", leido)
    local nuevo = fd:read("*a") or ""
    fd:close()
    leido = st.size
    local linea = nuevo:match("%[ERROR[^\n]*")
    return linea and (linea:match("%][^:]*:%d+: (.*)") or linea):sub(1, 200)
  end
  local function mostrar()
    local s = math.floor((vim.uv.now() - inicio) / 1000)
    local err = error_nuevo()
    if err then
      return terminar("Copilot falló: " .. err, vim.log.levels.ERROR)
    end
    if s >= 180 then
      return terminar("Copilot no respondió en 3 minutos.", vim.log.levels.WARN)
    end
    vim.notify(("Generando código con Copilot… %d s"):format(s), vim.log.levels.INFO,
      { title = "Copilot · código", id = "copilot_generar", timeout = false })
  end
  terminar = function(texto, nivel)
    if timer:is_closing() then return end
    timer:stop()
    timer:close()
    vim.notify(texto, nivel or vim.log.levels.INFO, { title = "Copilot · código", id = "copilot_generar", timeout = 3000 })
  end
  mostrar()
  timer:start(1000, 1000, vim.schedule_wrap(mostrar))
  return terminar
end

-- Precalienta CopilotChat (carga, autenticación y lista de modelos) la primera vez que
-- dejas de escribir tras arrancar: así la primera petición no espera esos pasos de red.
-- La interfaz se revisa al momento de precalentar: al arrancar todavía no está conectada
-- y la revisión temprana cancelaba siempre el precalentamiento (medido el 2026-12-09).
function M.precalentar()
  vim.api.nvim_create_autocmd("CursorHold", {
    once = true,
    callback = function()
      vim.defer_fn(function()
        if #vim.api.nvim_list_uis() == 0 then return end -- sesiones headless: nada
        local ok = pcall(require("lazy").load, { plugins = { "CopilotChat.nvim" } })
        if not ok then return end
        require("plenary.async").run(function()
          pcall(function() require("CopilotChat.client"):models() end)
        end)
      end, 1500)
    end,
  })
end

local function es_documento(ft)
  return ft == "quarto" or ft == "rmd" or ft == "markdown"
end

local function tipo_lenguaje(buf, fila)
  local ft = vim.bo[buf].filetype
  local nombre = vim.api.nvim_buf_get_name(buf):lower()
  local codigo = require("config.codigo")
  local zona = codigo.zona(buf, fila)
  if zona and zona.lang then
    return zona.lang, zona
  end
  if ft == "typst" or nombre:match("%.typ$") then
    return "typst"
  end
  if ft == "r" or ft == "rmd" then
    return "r"
  end
  if ft == "python" or nombre:match("%.ipynb$") then
    return "python"
  end
  if ft == "julia" then
    return "julia"
  end
  if ft == "sql" then
    return "sql"
  end

  if es_documento(ft) then
    local bloques = codigo.bloques(buf)
    local cercano, distancia
    for _, b in ipairs(bloques) do
      if b.lang then
        local d = fila < b.apertura and b.apertura - fila or fila > b.cierre and fila - b.cierre or 0
        if not distancia or d < distancia then
          cercano, distancia = b.lang, d
        end
      end
    end
    if cercano then
      return cercano
    end
    if ft == "rmd" then
      return "r"
    end
    local inicio = vim.api.nvim_buf_get_lines(buf, 0, math.min(40, vim.api.nvim_buf_line_count(buf)), false)
    local yaml = table.concat(inicio, "\n"):lower()
    if yaml:find("engine:%s*knitr") or yaml:find("knitr:") then
      return "r"
    elseif yaml:find("jupyter:") or yaml:find("engine:%s*python") then
      return "python"
    end
    return "auto"
  end
  return ft ~= "" and ft or "auto"
end

local function normalizar_lenguaje(lenguaje)
  local valor = tostring(lenguaje or "auto"):lower()
  return ({ py = "python", python3 = "python", rscript = "r" })[valor] or valor
end

local function contexto(buf, fila, selection, zona)
  if selection then
    return table.concat(vim.api.nvim_buf_get_lines(buf, selection[1], selection[2], false), "\n")
  end
  if zona then
    return table.concat(vim.api.nvim_buf_get_lines(buf, zona.ini - 1, zona.fin, false), "\n")
  end
  local total = vim.api.nvim_buf_line_count(buf)
  local desde, hasta = math.max(0, fila - 20), math.min(total, fila + 21)
  return table.concat(vim.api.nvim_buf_get_lines(buf, desde, hasta, false), "\n")
end

local function es_privado(buf)
  local nombre = vim.api.nvim_buf_get_name(buf)
  if nombre == "" then
    return false
  end
  if require("config.rutas").es_privado(nombre) then
    return true
  end
  local ruta = vim.fs.normalize(nombre):lower():gsub("\\", "/")
  local base = vim.fs.basename(ruta)
  return base:match("^%.env") ~= nil
    or ruta:find("/.git/", 1, true) ~= nil
    or ruta:find("/node_modules/", 1, true) ~= nil
end

local function lineas_codigo(respuesta)
  local lineas = vim.split(vim.trim(respuesta or ""), "\n", { plain = true })
  local inicio, fin, lenguaje
  for i, linea in ipairs(lineas) do
    local etiqueta = linea:match("^%s*```%s*(.-)%s*$")
    if etiqueta then
      inicio = i
      lenguaje = etiqueta:gsub("^%{", ""):gsub("%}$", ""):match("^([%w_+#.-]+)")
      break
    end
  end
  if inicio then
    for i = inicio + 1, #lineas do
      if lineas[i]:match("^%s*```+%s*$") then
        fin = i
        break
      end
    end
    if fin then
      local codigo = {}
      for i = inicio + 1, fin - 1 do
        codigo[#codigo + 1] = lineas[i]
      end
      return vim.split(vim.trim(table.concat(codigo, "\n")), "\n", { plain = true }), lenguaje
    end
  end
  return lineas, nil
end

local function bloque_quarto(codigo, lenguaje)
  local cerca = "```"
  for linea in codigo:gmatch("[^\n]+") do
    local ticks = linea:match("^%s*(```+)")
    if ticks and #ticks >= #cerca then
      cerca = string.rep("`", #ticks + 1)
    end
  end
  local lineas = { cerca .. "{" .. lenguaje .. "}" }
  vim.list_extend(lineas, vim.split(codigo, "\n", { plain = true }))
  lineas[#lineas + 1] = cerca
  return lineas
end

local function mostrar_propuesta(buf, winnr, cambio, esperado, reemplazo, lenguaje)
  if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= esperado then
    return avisar("El documento cambió mientras Copilot generaba; descarté la propuesta para no sobrescribirlo.", vim.log.levels.WARN)
  end

  -- Si se reemplaza código existente, se muestra qué cambia (− quita, + agrega);
  -- si solo se inserta, se muestra el código nuevo.
  local mostrar = cambio.lineas
  local ft = lenguaje == "r" and "r" or lenguaje == "python" and "python" or lenguaje
  if cambio.fin > cambio.inicio then
    local original = vim.api.nvim_buf_get_lines(buf, cambio.inicio, cambio.fin, false)
    local d = vim.diff(table.concat(original, "\n") .. "\n", table.concat(reemplazo, "\n") .. "\n", { ctxlen = 3 })
    if d and d ~= "" then
      mostrar = vim.split(vim.trim(d), "\n", { plain = true })
      ft = "diff"
    end
  end

  local vista = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(vista, 0, -1, false, mostrar)
  vim.bo[vista].buftype = "nofile"
  vim.bo[vista].bufhidden = "wipe"
  vim.bo[vista].swapfile = false
  vim.bo[vista].modifiable = false
  if ft and ft ~= "auto" then
    vim.bo[vista].filetype = ft
  end

  local ancho = math.max(40, math.min(vim.o.columns - 8, 100))
  local alto = math.max(4, math.min(vim.o.lines - 8, #mostrar + 2, 30))
  local ventana = vim.api.nvim_open_win(vista, true, {
    relative = "editor",
    width = ancho,
    height = alto,
    row = math.max(1, math.floor((vim.o.lines - alto) / 2) - 1),
    col = math.max(1, math.floor((vim.o.columns - ancho) / 2)),
    style = "minimal",
    border = "rounded",
    title = ft == "diff" and " Copilot · cambios propuestos " or " Copilot · código propuesto ",
    title_pos = "center",
    footer = " a / Enter aplicar · q / Esc descartar ", footer_pos = "center",
  })
  vim.wo[ventana].wrap = true
  vim.wo[ventana].linebreak = true
  vim.wo[ventana].number = false
  vim.wo[ventana].relativenumber = false
  vim.wo[ventana].cursorline = true

  local function cerrar()
    if vim.api.nvim_win_is_valid(ventana) then
      vim.api.nvim_win_close(ventana, true)
    end
  end
  local function descartar()
    cerrar()
    avisar("Propuesta descartada.")
  end
  local function aceptar()
    if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= esperado then
      cerrar()
      return avisar("El documento cambió; la propuesta no se aplicó.", vim.log.levels.WARN)
    end
    vim.api.nvim_buf_set_lines(buf, cambio.inicio, cambio.fin, false, reemplazo)
    local destino = math.min(cambio.inicio + (cambio.cursor_offset or 1), vim.api.nvim_buf_line_count(buf))
    if vim.api.nvim_win_is_valid(winnr) then
      vim.api.nvim_win_set_buf(winnr, buf)
      vim.api.nvim_win_set_cursor(winnr, { math.max(1, destino), 0 })
    end
    cerrar()
    avisar("Código aplicado. Revisa y guarda el documento.")
  end
  for _, tecla in ipairs({ "a", "<CR>" }) do
    vim.keymap.set("n", tecla, aceptar, { buffer = vista, nowait = true, desc = "Aplicar código generado" })
  end
  for _, tecla in ipairs({ "q", "<Esc>" }) do
    vim.keymap.set("n", tecla, descartar, { buffer = vista, nowait = true, desc = "Descartar código generado" })
  end
end

function M.abrir()
  local buf = vim.api.nvim_get_current_buf()
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local ventana = vim.api.nvim_get_current_win()
  local modo = vim.fn.mode(1)
  local cursor = vim.api.nvim_win_get_cursor(ventana)
  local fila = cursor[1]
  local seleccion
  if modo == "v" or modo == "V" or modo == "\22" then
    local inicio = vim.fn.getpos("v")[2]
    local fin = cursor[1]
    if inicio > 0 and fin > 0 then
      seleccion = { math.min(inicio, fin) - 1, math.max(inicio, fin) }
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
    end
  end

  if vim.bo[buf].buftype ~= "" then
    return avisar("Abre un archivo editable para generar código.", vim.log.levels.WARN)
  end
  if es_privado(buf) then
    return avisar("Este archivo está marcado como privado; no enviaré su contenido a Copilot.", vim.log.levels.WARN)
  end

  local lenguaje, zona = tipo_lenguaje(buf, fila)
  local ft = vim.bo[buf].filetype
  local documento = es_documento(ft)
  local contenido = contexto(buf, fila, seleccion, zona)
  if #contenido > 40000 then
    contenido = contenido:sub(1, 40000)
  end

  local desde, hasta
  if seleccion then
    desde, hasta = seleccion[1], seleccion[2]
  elseif documento and not zona then
    local actual = vim.api.nvim_buf_get_lines(buf, fila - 1, fila, false)[1] or ""
    if actual:match("^%s*$") then
      desde, hasta = fila - 1, fila
    else
      desde, hasta = fila, fila
    end
  else
    local actual = vim.api.nvim_buf_get_lines(buf, fila - 1, fila, false)[1] or ""
    if actual:match("^%s*$") then
      desde, hasta = fila - 1, fila
    else
      desde, hasta = fila, fila
    end
  end

  local titulo = seleccion and "Copilot · cambiar la selección" or "Copilot · generar código aquí"
  caja(titulo, function(peticion)
    local ok, chat = pcall(require, "CopilotChat")
    if not ok then
      return avisar("CopilotChat no está disponible. Abre :Lazy y revisa el plugin.", vim.log.levels.ERROR)
    end

    local envoltura = documento and not zona and "Inserta la respuesta como una nueva celda ejecutable de Quarto/Jupyter. " or ""
    local contexto_texto = contenido ~= "" and ("\n\nContexto relevante del documento:\n```" .. (lenguaje == "auto" and "markdown" or lenguaje) .. "\n" .. contenido .. "\n```") or ""
    local prompt = table.concat({
      "Genera código que cumpla esta petición: " .. vim.trim(peticion),
      "Lenguaje objetivo: " .. lenguaje .. ".",
      "El archivo tiene tipo " .. ft .. ". " .. envoltura,
      "Devuelve únicamente un bloque de código cercado con el lenguaje en su etiqueta, sin explicación antes ni después.",
      contexto_texto,
    }, "\n")

    local terminar = progreso()
    local iniciado, err = pcall(chat.ask, prompt, {
      headless = true,
      callback = function(respuesta)
        local lineas, lenguaje_respuesta = lineas_codigo(respuesta and respuesta.content)
        local codigo = vim.trim(table.concat(lineas, "\n"))
        if codigo == "" then
          return terminar("Copilot no devolvió un bloque de código.", vim.log.levels.WARN)
        end
        terminar("✓ Propuesta lista: revísala antes de aplicarla.")

        local final_lang = normalizar_lenguaje(lenguaje_respuesta or lenguaje)
        if final_lang == "auto" or final_lang == "text" or final_lang == "markdown" then
          final_lang = "python"
        end
        local insertar = vim.split(codigo, "\n", { plain = true })
        local cursor_offset = 1
        if documento and not zona then
          insertar = bloque_quarto(codigo, final_lang)
          cursor_offset = 2
          if desde == hasta then
            table.insert(insertar, 1, "")
            insertar[#insertar + 1] = ""
            cursor_offset = 3
          end
        end
        mostrar_propuesta(
          buf,
          ventana,
          { inicio = desde, fin = hasta, lineas = lineas, cursor_offset = cursor_offset },
          tick,
          insertar,
          final_lang
        )
      end,
    })
    if not iniciado then
      terminar("No se pudo iniciar Copilot: " .. tostring(err), vim.log.levels.ERROR)
    end
  end)
end

return M