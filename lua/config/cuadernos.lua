-- Cuadernos de Jupyter y Colab (.ipynb). Se abren como un documento de Quarto, con sus
-- salidas debajo de cada bloque, y al guardar siguen siendo cuadernos.
-- Se usan las mismas teclas: Enter, F6 y Shift+Enter ejecutan en la consola; F7 muestra el
-- cuaderno con gráficos en el navegador; F8 lo ejecuta completo y guarda las salidas.
local codigo = require("config.codigo")
local entornos = require("config.entornos")
local rutas = require("config.rutas")
local vista_fuente = require("config.vista_fuente")
local visor_pdf = require("config.pdf_viewer")

local M = {}

local espacio = vim.api.nvim_create_namespace("cuadernos")
local marcas = vim.api.nvim_create_namespace("cuadernos_errores")
local guion = rutas.config .. "/scripts/cuaderno.py"
local carpeta = vim.fs.normalize(vim.fn.stdpath("cache") .. "/cuadernos")
local paginas = {} -- vistas abiertas en el navegador
local ejecutando = {}

local function avisar(texto, nivel, dura)
  vim.notify(texto, nivel or vim.log.levels.INFO, {
    title = "Cuaderno",
    id = "cuadernos",
    timeout = dura and false or (nivel == vim.log.levels.ERROR and 10000 or 3000),
  })
end

local function archivo_de(buf)
  return vim.fs.normalize(vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":p"))
end

function M.es(buf)
  return vim.api.nvim_buf_get_name(buf or 0):lower():match("%.ipynb$") ~= nil
end

-- El guion se ejecuta con el entorno de documentos, que tiene jupytext y nbconvert
local function orden(...)
  local python = vim.fs.normalize("~/entornos/documentos/.venv" .. (rutas.es_windows and "/Scripts/python.exe" or "/bin/python"))
  return { python, "-I", guion, ... }
end

local function ultima_linea(texto)
  local ls = vim.split(vim.trim(texto or ""), "\n")
  return ls[#ls] ~= "" and ls[#ls] or "Error desconocido"
end

local function fecha(archivo)
  local s = vim.uv.fs_stat(archivo)
  return s and ("%d.%d"):format(s.mtime.sec, s.mtime.nsec)
end

-------------------------------------------------------------------------------
-- Abrir y guardar
-------------------------------------------------------------------------------

-- Muestra las salidas guardadas debajo de cada bloque
local function mostrar_salidas(buf, datos)
  vim.api.nvim_buf_clear_namespace(buf, espacio, 0, -1)
  local bloques = codigo.bloques(buf)
  if #bloques ~= #datos.salidas then
    return
  end
  for i, b in ipairs(bloques) do
    local virtuales = {}
    for _, l in ipairs(datos.salidas[i]) do
      virtuales[#virtuales + 1] = { { "  │ ", "NonText" }, { l, datos.errores[i] and "DiagnosticError" or "Comment" } }
    end
    if #virtuales > 0 then
      -- En la última línea de código: la línea que cierra el bloque se ve oculta
      vim.api.nvim_buf_set_extmark(buf, espacio, b.cierre - 2, 0, { virt_lines = virtuales })
    end
  end
end

local function leer(archivo)
  local iniciado, proceso = pcall(vim.system, orden("abrir", archivo), { text = true })
  if not iniciado then return nil, tostring(proceso) end
  local r = proceso:wait(60000)
  local ok, datos = pcall(vim.json.decode, r.stdout or "")
  if r.code ~= 0 or not ok then
    return nil, ultima_linea(r.stderr)
  end
  return datos
end

local function mapear_copilot(buf)
  vim.keymap.set("i", "<Tab>", function()
    if not vim.lsp.inline_completion.get({ bufnr = buf }) then
      return "<Tab>"
    end
  end, { buffer = buf, expr = true, desc = "Aceptar sugerencia de Copilot" })
end

local function abrir(buf, archivo)
  local lineas, datos, err = { "# Título", "", "```{python}", "", "```" }, nil, nil
  if vim.uv.fs_stat(archivo) then
    datos, err = leer(archivo)
    if not datos then
      -- Se muestra el archivo tal como es, para no arriesgarlo
      avisar("No se pudo abrir como cuaderno: " .. err, vim.log.levels.ERROR)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "No se pudo abrir el cuaderno.", "", tostring(err), "", "Corrige el error y usa :edit para reintentar." })
      vim.b[buf].cuaderno_crudo = true
      vim.bo[buf].modified = false
      vim.bo[buf].readonly = true
      vim.bo[buf].filetype = "text"
      return
    end
    lineas = vim.split(datos.texto:gsub("\n+$", ""), "\n", { plain = true })
  end
  local deshacer = vim.bo[buf].undolevels
  vim.bo[buf].undolevels = -1 -- deshacer no debe llegar a un archivo vacío
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lineas)
  vim.bo[buf].undolevels = deshacer
  vim.b[buf].cuaderno_fecha = fecha(archivo)
  vim.b[buf].cuaderno_crudo = false
  vim.bo[buf].modified = false
  vim.bo[buf].swapfile = false
  if vim.bo[buf].filetype ~= "quarto" then
    vim.bo[buf].filetype = "quarto"
  end
  mapear_copilot(buf)
  if datos then
    mostrar_salidas(buf, datos)
  end
end

local function actualizar_salidas(buf, archivo)
  vim.system(orden("abrir", archivo), { text = true }, vim.schedule_wrap(function(r)
    local ok, datos = pcall(vim.json.decode, r.stdout or "")
    if r.code == 0 and ok and vim.api.nvim_buf_is_valid(buf) then
      mostrar_salidas(buf, datos)
    end
  end))
end

local function guardar(buf, archivo)
  if vim.b[buf].cuaderno_crudo then
    return avisar("Este archivo está abierto solo para lectura", vim.log.levels.WARN)
  end
  local propio = archivo == archivo_de(buf)
  if ejecutando[archivo] then
    return avisar("El cuaderno se está ejecutando: guarda cuando termine, o detenlo con F8", vim.log.levels.WARN)
  end
  if propio and vim.b[buf].cuaderno_fecha ~= fecha(archivo) then
    local r = vim.fn.confirm("El cuaderno cambió fuera de Neovim (Claude, Colab u OneDrive).", "&Guardar lo mío\n&Cancelar", 2)
    if r ~= 1 then
      return
    end
  end
  -- "Guardar como": se parte del cuaderno original, para conservar salidas y metadatos
  if not propio and not vim.uv.fs_stat(archivo) and vim.uv.fs_stat(archivo_de(buf)) then
    vim.uv.fs_copyfile(archivo_de(buf), archivo)
  end
  local texto = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n") .. "\n"
  local r = vim.system(orden("guardar", archivo), { text = true, stdin = texto }):wait(60000)
  if r.code ~= 0 then
    return avisar("No se guardó: " .. ultima_linea(r.stderr), vim.log.levels.ERROR)
  end
  if propio then
    vim.bo[buf].modified = false
    vim.b[buf].cuaderno_fecha = fecha(archivo)
    vim.api.nvim_exec_autocmds("BufWritePost", { buffer = buf, modeline = false })
  end
  vim.api.nvim_echo({ { ('"%s" guardado'):format(vim.fn.fnamemodify(archivo, ":~:.")) } }, false, {})
  return true
end

-- Guarda si hay cambios. Dice si el archivo quedó al día.
local function al_dia(buf, archivo)
  if vim.bo[buf].modified or not vim.uv.fs_stat(archivo) then
    return guardar(buf, archivo) == true
  end
  return true
end

-------------------------------------------------------------------------------
-- Ver en el navegador
-------------------------------------------------------------------------------

local function texto_buffer(buf, archivo)
  if vim.api.nvim_buf_is_valid(buf) then
    return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
  end
  return table.concat(vim.fn.readfile(archivo), "\n")
end

local function hacer_pagina(archivo, buf, vista, al_terminar)
  vim.fn.mkdir(carpeta, "p")
  local pagina = ("%s/%s-%s.html"):format(carpeta, vim.fs.basename(archivo):gsub("%.ipynb$", ""):gsub("[^%w_-]", "_"), vim.fn.sha256(archivo):sub(1, 6))
  local args = orden(
    "html",
    archivo,
    pagina,
    tostring(vista.puerto),
    vista.token,
    rutas.config .. "/scripts/vista_fuente.js"
  )
  vim.system(args, { text = true, stdin = texto_buffer(buf, archivo) }, vim.schedule_wrap(function(r)
    if r.code ~= 0 then
      return avisar("No se pudo mostrar: " .. ultima_linea(r.stderr), vim.log.levels.ERROR)
    end
    al_terminar(pagina)
  end))
end

-- Exporta el cuaderno guardado a PDF con Quarto, usando sus salidas existentes sin ejecutar celdas.
function M.pdf()
  local buf = vim.api.nvim_get_current_buf()
  local archivo = archivo_de(buf)
  if not al_dia(buf, archivo) then
    return
  end
  local carpeta = vim.fs.dirname(archivo)
  local salida = vim.fs.basename(archivo):gsub("%.ipynb$", ".pdf")
  local orden = { "quarto", "render", archivo, "--to", "pdf", "--no-execute", "--output-dir", carpeta, "--output", salida }
  avisar("Exportando el cuaderno a PDF…", nil, true)
  local ok, proceso = pcall(vim.system, orden, {
    text = true,
    cwd = carpeta,
    env = entornos.completo({}),
    clear_env = true,
  }, vim.schedule_wrap(function(r)
    if r.code ~= 0 then
      local detalle = (r.stderr or "") .. "\n" .. (r.stdout or "")
      return avisar("No se pudo exportar a PDF: " .. ultima_linea(detalle), vim.log.levels.ERROR)
    end
    local pdf = vim.fs.joinpath(carpeta, salida)
    vim.b[buf].documento_resultado = pdf
    avisar("PDF creado: " .. salida)
    local abierto, err = visor_pdf.open(pdf)
    if not abierto then
      avisar("No se pudo abrir " .. pdf .. ": " .. tostring(err), vim.log.levels.ERROR)
    end
  end))
  if not ok then
    avisar("No se pudo iniciar Quarto: " .. tostring(proceso), vim.log.levels.ERROR)
  end
end
-- F7: abre el cuaderno en el navegador. Después se actualiza solo al guardar y al ejecutar.
function M.previa()
  local buf = vim.api.nvim_get_current_buf()
  local archivo = archivo_de(buf)
  if not al_dia(buf, archivo) then
    return
  end
  local vista = paginas[archivo]
  if not vista then
    local puerto, token, err = vista_fuente.nueva(buf, archivo)
    if not puerto then
      return avisar("No se pudo iniciar el salto a Neovim: " .. tostring(err), vim.log.levels.ERROR)
    end
    vista = { puerto = puerto, token = token }
    paginas[archivo] = vista
  end
  avisar("Preparando la vista…", nil, true)
  hacer_pagina(archivo, buf, vista, function(pagina)
    vista.pagina = pagina
    avisar("Vista abierta. Haz clic en texto o código para volver a Neovim")
    vim.ui.open(pagina)
  end)
end

-------------------------------------------------------------------------------
-- Ejecutar completo
-------------------------------------------------------------------------------

local function marcar_error(buf, fallo)
  local b = codigo.bloques(buf)[fallo.celda]
  if not b then
    return
  end
  local linea = math.min(b.ini + fallo.linea - 1, b.cierre)
  vim.diagnostic.set(marcas, buf, {
    { lnum = linea - 1, col = 0, message = fallo.texto, severity = vim.diagnostic.severity.ERROR, source = "cuaderno" },
  })
  vim.fn.setqflist({}, " ", { title = "Cuaderno", items = { { bufnr = buf, lnum = linea, text = fallo.texto, type = "E" } } })
  return linea
end

-- Orden que arranca el núcleo con el entorno elegido. Si no tiene ipykernel, uv lo agrega
-- solo mientras se ejecuta: en ese caso también devuelve lo que va antes de la orden.
local function nucleo(lang, e)
  if lang == "r" then
    -- En Windows, R.exe solo lanza Rterm.exe: al detener el núcleo quedaba Rterm abierto
    local exe = e.r .. "/R"
    if rutas.es_windows then
      exe = vim.uv.fs_stat(e.r .. "/Rterm.exe") and (e.r .. "/Rterm.exe")
        or vim.uv.fs_stat(e.r .. "/x64/Rterm.exe") and (e.r .. "/x64/Rterm.exe")
        or (e.r .. "/R.exe")
    end
    return { exe, "--slave", "-e", "IRkernel::main()", "--args", "{connection_file}" }, {}, {}
  end
  local antes, v = entornos.con_jupyter(e, { "ipykernel" })
  return { #antes > 0 and "@python" or e.python, "-m", "ipykernel_launcher", "-f", "{connection_file}" }, v, antes
end

local function detener(archivo)
  local p = ejecutando[archivo]
  p.detenido = true
  if rutas.es_windows then
    vim.system({ "taskkill", "/T", "/F", "/PID", tostring(p.proceso.pid) })
  else
    p.proceso:kill("sigterm")
  end
end

-- F8: ejecuta todas las celdas y guarda las salidas en el cuaderno
function M.ejecutar(temporal)
  local buf = vim.api.nvim_get_current_buf()
  local archivo = archivo_de(buf)
  if ejecutando[archivo] then
    return vim.ui.select({ "Detenerla", "Dejar que siga" }, { prompt = "El cuaderno se está ejecutando" }, function(r)
      if r == "Detenerla" and ejecutando[archivo] then
        detener(archivo)
      end
    end)
  end
  if not al_dia(buf, archivo) then
    return
  end
  local lang = entornos.lenguajes(buf)[1]
  if not lang then
    return avisar("El cuaderno no tiene código de R ni de Python", vim.log.levels.WARN)
  end
  local e = entornos.de(lang, buf, temporal)
  if lang == "r" and not (e and vim.fn.glob((e.biblioteca or vim.fs.normalize(vim.env.LOCALAPPDATA .. "/R/win-library/" .. (e.version_r or ""):match("^%d+%.%d+"))) .. "/IRkernel") ~= "") and e.gestor ~= "Pixi" then
    return avisar(
      "Este R no tiene IRkernel, que ejecuta cuadernos de R. Instálalo con install.packages(\"IRkernel\").\nEntretanto, puedes enviar los bloques a la consola con F6",
      vim.log.levels.WARN
    )
  end

  local args, v, copia
  if e.gestor == "Colab" then
    -- Colab recibe una copia y devuelve otra con las salidas
    vim.fn.mkdir(carpeta, "p")
    copia = carpeta .. "/colab-" .. vim.fn.sha256(archivo):sub(1, 8)
    vim.uv.fs_copyfile(archivo, copia .. ".ipynb")
    vim.fn.delete(copia .. "_output.ipynb")
    args = vim.list_extend(entornos.orden_colab(), { "exec", "-s", e.sesion, "--timeout", "0", "-f", copia .. ".ipynb" })
    v = {}
  else
    local n, mas, antes = nucleo(lang, e)
    v = vim.tbl_extend("force", (entornos.variables(buf, { lang }, temporal)), mas)
    v.NV_NUCLEO = vim.json.encode(n)
    args = vim.list_extend(antes, orden("ejecutar", archivo))
  end

  local inicio, texto = vim.uv.hrtime(), ""
  local nombre = vim.fs.basename(archivo)
  vim.diagnostic.reset(marcas, buf)
  avisar(("Ejecutando %s con %s…"):format(nombre, entornos.titulo(e)), nil, true)
  local recibir = vim.schedule_wrap(function(d)
    texto = texto .. d
    local paso = d:match("celda (%d+/%d+)%s*$")
    if paso and ejecutando[archivo] then
      avisar(("Ejecutando %s con %s: celda %s"):format(nombre, entornos.titulo(e), paso), nil, true)
    end
  end)
  local p = {}
  ejecutando[archivo] = p
  p.proceso = vim.system(args, {
    text = true,
    cwd = vim.fs.dirname(archivo),
    env = entornos.completo(v),
    clear_env = true,
    stdout = function(_, d)
      if d then
        recibir(d)
      end
    end,
    stderr = function(_, d)
      if d then
        recibir(d)
      end
    end,
  }, vim.schedule_wrap(function(r)
    ejecutando[archivo] = nil
    if p.detenido then
      return avisar("Ejecución detenida: el cuaderno quedó como estaba", vim.log.levels.WARN)
    end
    if copia and vim.uv.fs_stat(copia .. "_output.ipynb") then
      local volcado = vim.system(orden("volcar", archivo, copia .. "_output.ipynb"), { text = true }):wait(60000)
      if volcado.code ~= 0 then
        return avisar(ultima_linea(volcado.stderr), vim.log.levels.ERROR)
      end
    end
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    vim.b[buf].cuaderno_fecha = fecha(archivo)
    actualizar_salidas(buf, archivo)
    if paginas[archivo] then
      hacer_pagina(archivo, buf, paginas[archivo], function() end)
    end
    local ok, fallo = pcall(vim.json.decode, texto:match("FALLO ({[^\n]+})") or "")
    if r.code == 0 then
      avisar(("%s ejecutado en %.0f s"):format(nombre, (vim.uv.hrtime() - inicio) / 1e9))
    elseif ok and fallo then
      local linea = marcar_error(buf, fallo)
      avisar(("%s%s"):format(linea and ("Línea %d: "):format(linea) or "", fallo.texto), vim.log.levels.ERROR)
    else
      avisar("No se pudo ejecutar: " .. ultima_linea((texto:gsub("\27%[[%d;]*%a", ""))), vim.log.levels.ERROR)
    end
  end))
end

-------------------------------------------------------------------------------

function M.setup()
  local grupo = vim.api.nvim_create_augroup("cuadernos", { clear = true })
  vim.api.nvim_create_autocmd("BufReadCmd", {
    group = grupo,
    pattern = "*.ipynb",
    callback = function(ev)
      local archivo = vim.fs.normalize(vim.fn.fnamemodify(ev.file, ":p"))
      abrir(ev.buf, archivo)
      vim.api.nvim_exec_autocmds("BufReadPost", { buffer = ev.buf, modeline = false })
    end,
  })
  vim.api.nvim_create_autocmd("BufNewFile", {
    group = grupo,
    pattern = "*.ipynb",
    callback = function(ev)
      abrir(ev.buf, vim.fs.normalize(vim.fn.fnamemodify(ev.file, ":p")))
    end,
  })
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    group = grupo,
    pattern = "*.ipynb",
    callback = function(ev)
      guardar(ev.buf, vim.fs.normalize(vim.fn.fnamemodify(ev.file, ":p")))
    end,
  })
  -- La vista del navegador se actualiza al guardar
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = grupo,
    pattern = "*.ipynb",
    callback = function(ev)
      local archivo = archivo_de(ev.buf)
      if paginas[archivo] then
        hacer_pagina(archivo, ev.buf, paginas[archivo], function() end)
      end
    end,
  })
  vim.api.nvim_create_autocmd("BufDelete", {
    group = grupo,
    pattern = "*.ipynb",
    callback = function(ev)
      local archivo = archivo_de(ev.buf)
      local vista = paginas[archivo]
      paginas[archivo] = nil
      if vista then
        vista_fuente.cerrar(vista.token)
      end
    end,
  })
  -- Al salir, detiene lo que se esté ejecutando y borra las páginas, que pueden tener datos
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = grupo,
    callback = function()
      for archivo in pairs(ejecutando) do
        detener(archivo)
      end
      for _, vista in pairs(paginas) do
        vista_fuente.cerrar(vista.token)
        if vista.pagina then
          vim.fn.delete(vista.pagina)
          vim.fn.delete(vista.pagina .. ".js")
        end
      end
      for _, f in ipairs(vim.fn.glob(carpeta .. "/colab-*", true, true)) do
        vim.fn.delete(f)
      end
    end,
  })
end

return M
