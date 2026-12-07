-- Generación contextual de código con CopilotChat para archivos, Quarto y cuadernos.
local M = {}

local function avisar(texto, nivel)
  vim.notify(texto, nivel or vim.log.levels.INFO, { title = "Copilot · código" })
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

  local vista = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(vista, 0, -1, false, cambio.lineas)
  vim.bo[vista].buftype = "nofile"
  vim.bo[vista].bufhidden = "wipe"
  vim.bo[vista].swapfile = false
  vim.bo[vista].modifiable = false
  local ft = lenguaje == "r" and "r" or lenguaje == "python" and "python" or lenguaje
  if ft and ft ~= "auto" then
    vim.bo[vista].filetype = ft
  end

  local ancho = math.max(40, math.min(vim.o.columns - 8, 88))
  local alto = math.max(4, math.min(vim.o.lines - 8, #cambio.lineas + 2, 22))
  local ventana = vim.api.nvim_open_win(vista, true, {
    relative = "editor",
    width = ancho,
    height = alto,
    row = math.max(1, math.floor((vim.o.lines - alto) / 2) - 1),
    col = math.max(1, math.floor((vim.o.columns - ancho) / 2)),
    style = "minimal",
    border = "rounded",
    title = " Copilot · propuesta · a aplicar · q descartar ",
    title_pos = "center",
  })
  vim.wo[ventana].wrap = false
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

  vim.ui.input({ prompt = "Copilot · generar código › " }, function(peticion)
    if not peticion or vim.trim(peticion) == "" then
      return
    end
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

    vim.notify("Generando código con Copilot…", vim.log.levels.INFO, { title = "Copilot" })
    local iniciado, err = pcall(chat.ask, prompt, {
      headless = true,
      callback = function(respuesta)
        local lineas, lenguaje_respuesta = lineas_codigo(respuesta and respuesta.content)
        local codigo = vim.trim(table.concat(lineas, "\n"))
        if codigo == "" then
          return avisar("Copilot no devolvió un bloque de código.", vim.log.levels.WARN)
        end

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
      avisar("No se pudo iniciar Copilot: " .. tostring(err), vim.log.levels.ERROR)
    end
  end)
end

return M