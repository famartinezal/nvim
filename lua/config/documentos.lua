-- Vista previa y compilación de Quarto, Typst y cuadernos (.ipynb), con las mismas teclas:
-- F7 abre o cierra la vista previa, F8 compila y abre el resultado.
-- Los errores se marcan en su línea y quedan en la lista quickfix.
local rutas = require("config.rutas")
local entornos = require("config.entornos")
local cuadernos = require("config.cuadernos")
local vista_fuente = require("config.vista_fuente")

local M = {}

local marcas = vim.api.nvim_create_namespace("documentos")
local previas = {} -- vistas previas de Quarto abiertas, por documento
local registros = {} -- última salida completa, por documento

local function avisar(texto, nivel, dura)
  vim.notify(texto, nivel or vim.log.levels.INFO, {
    title = "Documento",
    id = "documentos",
    timeout = dura and false or (nivel == vim.log.levels.ERROR and 10000 or 3000),
  })
end

local function archivo_de(buf)
  return vim.fs.normalize(vim.api.nvim_buf_get_name(buf))
end

-- Guarda el documento y dice de qué tipo es
local function preparar()
  local buf = vim.api.nvim_get_current_buf()
  local tipo = vim.bo[buf].filetype
  if tipo ~= "quarto" and tipo ~= "rmd" and tipo ~= "typst" then
    avisar("Esta tecla es para documentos de Quarto o Typst", vim.log.levels.WARN)
    return nil
  end
  if vim.api.nvim_buf_get_name(buf) == "" then
    avisar("Guarda primero el documento con un nombre", vim.log.levels.WARN)
    return nil
  end
  vim.cmd("silent update")
  return buf, tipo, archivo_de(buf)
end

-- Texto sin colores de terminal
local function limpiar(texto)
  return (texto:gsub("\27%[[%d;]*[%a]", ""):gsub("\r+\n", "\n"):gsub("\r", "\n"))
end

-------------------------------------------------------------------------------
-- Errores
-------------------------------------------------------------------------------

local function limpiar_errores(buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.diagnostic.reset(marcas, buf)
  end
end

local function mostrar_errores(buf, errores, marcar)
  local lista = {}
  for _, e in ipairs(errores) do
    lista[#lista + 1] = {
      bufnr = e.archivo and nil or buf,
      filename = e.archivo,
      lnum = e.linea or 1,
      col = e.col or 1,
      text = e.texto:gsub("\n", " "),
      type = e.tipo or "E",
    }
  end
  vim.fn.setqflist({}, " ", { title = "Documento", items = lista })
  local e = errores[1]
  if marcar and e.linea and vim.api.nvim_buf_is_valid(buf) then
    vim.diagnostic.set(marcas, buf, {
      {
        lnum = math.min(e.linea, vim.api.nvim_buf_line_count(buf)) - 1,
        col = 0,
        message = e.texto,
        severity = vim.diagnostic.severity.ERROR,
        source = "quarto",
      },
    })
  end
  local donde = e.linea and ("Línea %d: "):format(e.linea) or ""
  local mas = #errores > 1 and ("\n(y %d más: <leader>xq)"):format(#errores - 1) or ""
  avisar(donde .. e.texto .. mas, vim.log.levels.ERROR)
end

-- Fila del documento donde está un fragmento de código seguido
local function buscar_fragmento(buf, fragmento)
  while fragmento[1] and not fragmento[1]:find("%S") do
    table.remove(fragmento, 1)
  end
  while #fragmento > 0 and not fragmento[#fragmento]:find("%S") do
    table.remove(fragmento)
  end
  if #fragmento == 0 then
    return nil
  end
  local ls = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for i = 1, #ls - #fragmento + 1 do
    local igual = true
    for j, f in ipairs(fragmento) do
      if vim.trim(ls[i + j - 1]) ~= vim.trim(f) then
        igual = false
        break
      end
    end
    if igual then
      return i
    end
  end
end

-- Encuentra en la salida de Quarto qué falló y en qué línea del documento
local function error_de_quarto(buf, texto, python)
  if texto:find("ermission denied") or texto:find("os error 32", 1, true) or texto:find("os error 5", 1, true) then
    return { texto = "El resultado está abierto en otro programa (Word, por ejemplo). Ciérralo y repite." }
  end
  if texto:find("Jupyter is not available", 1, true) or texto:find("No module named 'nbformat'", 1, true) then
    return {
      texto = ("Este Python no tiene Jupyter: %s\nElige otro entorno con F9, o agrégalo al proyecto: uv add --dev ipykernel nbclient nbformat pyyaml"):format(
        python or "?"
      ),
    }
  end
  if texto:find("The rmarkdown package is not available", 1, true) or texto:find("The knitr package is not available", 1, true) then
    return {
      texto = "Este entorno de R no tiene rmarkdown y knitr.\nEn rv: rv.exe add rmarkdown knitr   En Pixi: pixi add r-rmarkdown r-knitr\nO elige otro entorno con F9",
    }
  end

  local ls = vim.split(texto, "\n", { plain = true })

  -- Python: muestra la celda entre rayas y después "Cell In[1], line 3"
  local celda = texto:match("executing the following cell:%s*\n%-+\n(.-)\n%-+\n")
  if celda then
    local inicio = buscar_fragmento(buf, vim.split(celda, "\n", { plain = true }))
    local n = tonumber(texto:match("Cell%s+In%s*%[%d+%],%s+line%s+(%d+)"))
    local mensaje
    for _, l in ipairs(ls) do
      if l:match("^[%a_][%w_%.]*: ") and not l:match("^WARN") and not l:match("^ERROR") then
        mensaje = l
      elseif l:match("^[%a_][%w_%.]*Error%s*$") then
        mensaje = mensaje or vim.trim(l)
      end
    end
    return { texto = mensaje or "Falló un bloque de Python", linea = inicio and inicio + (n or 1) - 1 }
  end

  -- R: "Quitting from informe.qmd:23-25 [etiqueta]"
  local a, b = texto:match("Quitting from [^\n]-:(%d+)%-(%d+)")
  if not a then
    a, b = texto:match("Quitting from lines (%d+)%-(%d+)")
  end
  if a then
    local mensaje, dentro = {}, false
    for _, l in ipairs(ls) do
      if l:match("^Error") then
        mensaje, dentro = {}, true
      elseif dentro and (not l:find("%S") or l:match("^Quitting") or l:match("^Calls:") or l:match("^Backtrace")) then
        dentro = false
      end
      if dentro and #mensaje < 6 then
        mensaje[#mensaje + 1] = l
      end
    end
    local linea = tonumber(a) + 1
    local n = table.concat(mensaje, "\n"):match("<text>:(%d+):%d+")
    if n then
      linea = tonumber(a) + tonumber(n)
    end
    return { texto = #mensaje > 0 and table.concat(mensaje, "\n") or "Falló un bloque de R", linea = linea }
  end

  -- Encabezado YAML u opciones de un bloque
  local l1, m1 = texto:match("%(line (%d+), columns? [%d%-]+%)%s*([^\n]+)")
  if l1 then
    return { texto = m1, linea = tonumber(l1) }
  end
  local m2, l2 = texto:match("YAMLException: ([^\n]-) %((%d+):%d+%)")
  if l2 then
    return { texto = "Encabezado YAML: " .. m2, linea = tonumber(l2) }
  end

  -- Typst: el error señala el .typ generado; se busca esa línea en el documento
  local m3, n3 = texto:match("error: ([^\n]+)\n[^\n]-%.typ:(%d+):%d+")
  if m3 then
    local origen = texto:match("\n%s*" .. n3 .. " │ ([^\n]+)")
    return { texto = "Typst: " .. m3, linea = origen and buscar_fragmento(buf, { origen }) }
  end

  for _, l in ipairs(ls) do
    local m = l:match("^ERROR: (.+)$") or l:match("^Error: (.+)$")
    if m then
      return { texto = m }
    end
  end
  return { texto = "Quarto falló. El detalle está en <leader>qj" }
end

-------------------------------------------------------------------------------
-- Quarto
-------------------------------------------------------------------------------

-- Entorno con el que se compila: lo que va antes de "quarto", las variables y el Python.
-- Si el proyecto define su Python en el archivo _environment y no se eligió otro, se respeta.
local function entorno_quarto(buf, temporal)
  local langs = entornos.lenguajes(buf)
  local v, usados = entornos.variables(buf, #langs > 0 and langs or nil, temporal)
  if not v.RETICULATE_PYTHON then -- un bloque de R también puede llamar a Python
    v.RETICULATE_PYTHON = vim.env.RETICULATE_PYTHON or entornos.python_de(buf)
  end
  local _, a_mano = entornos.de("python", buf, temporal)
  local propio = not a_mano and vim.env.QUARTO_PYTHON
  if not a_mano then
    for _, f in ipairs(vim.fs.find({ "_environment", "_environment.local" }, { path = vim.fs.dirname(archivo_de(buf)), upward = true, limit = 4 })) do
      for l in io.lines(f) do
        propio = propio or l:match("^%s*QUARTO_PYTHON%s*=%s*(.+)$")
      end
    end
  end
  if propio then
    return {}, entornos.completo((entornos.variables(buf, { "r" }, temporal))), propio
  end
  local antes = {}
  -- Jupyter solo hace falta si el documento tiene Python y no tiene R (con R lo ejecuta knitr)
  if usados.python and #langs == 1 and langs[1] == "python" then
    local mas
    antes, mas = entornos.con_jupyter(usados.python)
    v = vim.tbl_extend("force", v, mas)
    if #antes > 0 then
      v.QUARTO_PYTHON = nil
      avisar("El entorno no tiene Jupyter: uv lo agrega solo para esta compilación", nil, true)
    end
  end
  return antes, entornos.completo(v), usados.python and usados.python.python
end

-- Formatos del documento. Se consultan a Quarto porque pueden venir del proyecto.
local function con_formato(buf, archivo, elegir, seguir)
  local encabezado = {}
  for i, l in ipairs(vim.api.nvim_buf_get_lines(buf, 0, 200, false)) do
    if i > 1 and l:match("^%-%-%-%s*$") then
      break
    end
    encabezado[#encabezado + 1] = l
  end
  local huella = table.concat(encabezado, "\n")
  local guardado = vim.b[buf].quarto_formatos

  local function decidir(formatos)
    if elegir then
      formatos = vim.deepcopy(formatos)
      for _, formato in ipairs({ "html", "pdf", "docx", "typst", "revealjs", "pptx", "epub", "gfm" }) do
        if not vim.tbl_contains(formatos, formato) then
          formatos[#formatos + 1] = formato
        end
      end
    end
    if #formatos < 2 then
      return seguir(formatos[1])
    end
    local ultimo = vim.b[buf].quarto_formato
    if ultimo and not elegir and vim.tbl_contains(formatos, ultimo) then
      return seguir(ultimo)
    end
    vim.ui.select(formatos, { prompt = "Formato" }, function(f)
      if f then
        vim.b[buf].quarto_formato = f
        seguir(f)
      end
    end)
  end

  if not elegir and guardado and guardado.huella == huella then
    return decidir(guardado.formatos)
  end
  avisar("Leyendo el documento…", nil, true)
  vim.system({ "quarto", "inspect", archivo }, { text = true, cwd = vim.fs.dirname(archivo) }, function(r)
    vim.schedule(function()
      local ok, datos = pcall(vim.json.decode, r.stdout or "")
      if r.code ~= 0 or not ok then
        local salida = limpiar((r.stdout or "") .. (r.stderr or ""))
        registros[archivo] = salida
        return mostrar_errores(buf, { error_de_quarto(buf, salida) }, true)
      end
      local formatos = vim.tbl_keys(datos.formats or {})
      table.sort(formatos)
      vim.b[buf].quarto_formatos = { huella = huella, formatos = formatos }
      decidir(formatos)
    end)
  end)
end

-- Bloque que se está ejecutando, para mostrar el avance
local function avance(texto)
  local i, n, nombre = texto:match("(%d+)/(%d+)%s+%[([^%]\n]+)%]%s*$")
  if not i then
    i, n, nombre = texto:match("Cell (%d+)/(%d+): '([^'\n]*)'[^\n]*$")
  end
  return i and vim.trim(("bloque %s de %s %s"):format(i, n, nombre))
end

-- Ejecuta quarto y va entregando la salida limpia
local function ejecutar(antes, args, carpeta, env, al_recibir, al_terminar)
  local cola = vim.schedule_wrap(function(datos)
    al_recibir(limpiar(datos))
  end)
  local function recibir(_, datos)
    if datos then
      cola(datos)
    end
  end
  local orden = vim.list_extend(vim.list_extend(vim.deepcopy(antes), { "quarto" }), args)
  local ok, proceso = pcall(vim.system, orden, {
    text = true,
    cwd = carpeta,
    env = env,
    clear_env = true,
    stdout = recibir,
    stderr = recibir,
  }, vim.schedule_wrap(al_terminar))
  if not ok then
    avisar("No se pudo ejecutar quarto: " .. tostring(proceso), vim.log.levels.ERROR)
    return nil
  end
  return proceso
end

-- Ruta del resultado que anuncia Quarto ("Output created: _site/informe.pdf")
local function resultado(texto, archivo)
  local salida
  for s in texto:gmatch("Output created: ([^\n]+)") do
    salida = vim.fs.normalize(vim.trim(s))
  end
  if not salida then
    return nil
  end
  if vim.uv.fs_stat(salida) and (salida:match("^%a:/") or salida:match("^/")) then
    return salida
  end
  for carpeta in vim.fs.parents(archivo) do
    local ruta = vim.fs.normalize(carpeta .. "/" .. salida)
    if vim.uv.fs_stat(ruta) then
      return ruta
    end
  end
end

local function abrir(ruta)
  local ok, err = require("config.pdf_viewer").open(ruta)
  if not ok then
    avisar("No se pudo abrir " .. ruta .. ": " .. err, vim.log.levels.ERROR)
  end
end

local function segundos(inicio)
  return ("%.0f s"):format((vim.uv.hrtime() - inicio) / 1e9)
end

local compilando = {}

local function compilar_quarto(buf, archivo, elegir, temporal)
  if compilando[archivo] then
    return avisar("Este documento ya se está compilando", vim.log.levels.WARN)
  end
  con_formato(buf, archivo, elegir, function(formato)
    local nombre = vim.fs.basename(archivo)
    local antes, env, python = entorno_quarto(buf, temporal)
    local args = { "render", archivo }
    if formato then
      vim.list_extend(args, { "--to", formato })
    end
    local texto, inicio = "", vim.uv.hrtime()
    avisar(("Compilando %s…"):format(nombre), nil, true)
    compilando[archivo] = ejecutar(antes, args, vim.fs.dirname(archivo), env, function(datos)
      texto = texto .. datos
      local paso = avance(datos)
      if paso and compilando[archivo] then
        avisar(("Compilando %s: %s"):format(nombre, paso), nil, true)
      end
    end, function(r)
      compilando[archivo] = nil
      registros[archivo] = texto
      if r.code ~= 0 then
        return mostrar_errores(buf, { error_de_quarto(buf, texto, python) }, true)
      end
      limpiar_errores(buf)
      local salida = resultado(texto, archivo)
      local nota = ""
      if formato == "typst" then
        nota = "; PDF sin salto al fuente en Sumatra; F7 abre la vista enlazada"
      elseif salida and salida:lower():match("%.html?$") then
        -- F8 deja el HTML limpio para compartir; el enlace al código solo va en la vista de F7
        nota = ". Este HTML no lleva al código: para saltar con clic, usa F7"
      end
      avisar(("%s listo en %s%s"):format(salida and vim.fs.basename(salida) or nombre, segundos(inicio), nota))
      if salida then
        vim.b[buf].documento_resultado = salida
        abrir(salida)
      end
    end)
  end)
end

-- En Windows hay que cerrar también los procesos que abrió quarto
local function cerrar_proceso(proceso, esperar)
  if rutas.es_windows then
    local t = vim.system({ "taskkill", "/T", "/F", "/PID", tostring(proceso.pid) }, { text = true })
    if esperar then
      t:wait(3000)
    end
  else
    proceso:kill("sigterm")
  end
end

local sin_previa = { docx = "Word", odt = "Writer", pptx = "PowerPoint", epub = "EPUB", latex = "LaTeX" }

local function previa_quarto(buf, archivo, elegir)
  if previas[archivo] then
    local p = previas[archivo]
    previas[archivo] = nil
    cerrar_proceso(p.proceso)
    vista_fuente.cerrar(p.token)
    limpiar_errores(buf)
    return avisar("Vista previa cerrada")
  end
  con_formato(buf, archivo, elegir, function(formato)
    if formato and sin_previa[formato:match("^%a+")] then
      vim.b[buf].quarto_formato = nil
      return avisar(("%s no tiene vista previa: usa F8"):format(sin_previa[formato:match("^%a+")]), vim.log.levels.WARN)
    end
    local nombre = vim.fs.basename(archivo)
    local antes, env, python = entorno_quarto(buf)
    local puerto, token, err = vista_fuente.nueva(buf, archivo)
    if not puerto then
      return avisar("No se pudo iniciar el salto a Neovim: " .. tostring(err), vim.log.levels.ERROR)
    end
    env = env or {}
    -- Las rutas van con %XX en lo que no es ASCII: en Windows el filtro de Pandoc lee las
    -- variables en la página de códigos ANSI y una tilde (AMTEC_segmentación) llegaba
    -- rota: «cannot encode character '\65533'» (2026-12-16). El filtro las decodifica.
    local function solo_ascii(ruta)
      return (ruta:gsub("[%%\128-\255]", function(c) return ("%%%02X"):format(c:byte()) end))
    end
    env.NVIM_SOURCE_PREVIEW_FILE = solo_ascii(archivo)
    env.NVIM_SOURCE_PREVIEW_PORT = tostring(puerto)
    env.NVIM_SOURCE_PREVIEW_TOKEN = token
    env.NVIM_SOURCE_PREVIEW_JS = solo_ascii(rutas.config .. "/scripts/vista_fuente.js")
    local args = {
      "preview",
      archivo,
      "--no-browser",
      "--lua-filter",
      rutas.config .. "/scripts/quarto_vista_fuente.lua",
    }
    -- Quarto→Typst no genera datos de posición fuente para el PDF. F7 usa HTML
    -- enlazado al QMD; F8 genera un PDF que Sumatra no puede sincronizar.
    local formato_previa = formato == "typst" and "html" or formato
    if formato_previa then
      vim.list_extend(args, { "--to", formato_previa })
    end
    local p = { texto = "", inicio = vim.uv.hrtime(), token = token, previa_html_typst = formato == "typst" }

    -- Quarto no avisa cuándo termina de escribir un error: se espera a que calle
    local function revisar_error()
      p.turno = (p.turno or 0) + 1
      local turno = p.turno
      vim.defer_fn(function()
        if previas[archivo] == p and p.turno == turno then
          registros[archivo] = p.texto
          mostrar_errores(buf, { error_de_quarto(buf, p.texto, python) }, true)
          p.texto = ""
        end
      end, 500)
    end

    avisar(("Preparando la vista previa de %s…"):format(nombre), nil, true)
    previas[archivo] = p
    p.proceso = ejecutar(antes, args, vim.fs.dirname(archivo), env, function(datos)
      if previas[archivo] ~= p then
        return
      end
      p.texto = p.texto .. datos
      local url = not p.abierta and p.texto:match("Browse at (http[^%s]+)")
      local paso = avance(datos)
      if url then
        p.abierta = url
        vim.ui.open(url)
        if p.previa_html_typst then
          avisar("Vista HTML abierta: clic vuelve al QMD; F8 genera PDF sin salto al fuente")
        end
      end
      if p.texto:find("Watching files for changes", 1, true) then
        registros[archivo] = p.texto
        limpiar_errores(buf)
        avisar(("%s al día (%s)"):format(nombre, segundos(p.inicio)))
        -- La dirección llega justo después de este mensaje
        p.texto = p.texto:match("Watching files for changes(.*)$")
      elseif p.texto:find("\nERROR: ") or p.texto:find("^ERROR: ") or p.texto:find("WARN: Error encountered", 1, true) then
        revisar_error()
      elseif paso then
        avisar(("Actualizando %s: %s"):format(nombre, paso), nil, true)
      end
    end, function(r)
      if previas[archivo] ~= p then
        return -- se cerró con F7
      end
      previas[archivo] = nil
      vista_fuente.cerrar(p.token)
      if p.texto:find("%S") then
        registros[archivo] = p.texto
      end
      if r.code ~= 0 then
        mostrar_errores(buf, { error_de_quarto(buf, registros[archivo] or "", python) }, true)
      end
    end)
    if not p.proceso then
      previas[archivo] = nil
      vista_fuente.cerrar(p.token)
    end
  end)
end

-------------------------------------------------------------------------------
-- Typst
-------------------------------------------------------------------------------

local function raiz_typst(archivo)
  return vim.env.TYPST_ROOT or vim.fs.root(archivo, { "typst.toml", ".git" }) or vim.fs.dirname(archivo)
end

local function compilar_typst(buf, archivo)
  local pdf = archivo:gsub("%.typ$", "") .. ".pdf"
  local inicio = vim.uv.hrtime()
  vim.system(
    { "typst", "compile", "--diagnostic-format", "short", "--root", raiz_typst(archivo), archivo, pdf },
    { text = true, cwd = vim.fs.dirname(archivo) },
    vim.schedule_wrap(function(r)
      local texto = limpiar(r.stderr or "")
      registros[archivo] = texto
      if r.code == 0 then
        vim.b[buf].documento_resultado = pdf
        avisar(("%s listo en %.1f s; F7 abre la vista interactiva con salto al código"):format(vim.fs.basename(pdf), (vim.uv.hrtime() - inicio) / 1e9))
        return abrir(pdf)
      end
      local errores = {}
      for l in texto:gmatch("[^\n]+") do
        local f, n, c, m = l:match("^(.-):(%d+):(%d+): error: (.+)$")
        if f then
          f = f:gsub("^\\\\%?\\", "")
          local otro = vim.fs.normalize(f):lower() ~= archivo:lower()
          errores[#errores + 1] = { archivo = otro and vim.fs.normalize(f) or nil, linea = tonumber(n), col = tonumber(c), texto = m }
        end
      end
      if #errores == 0 then
        errores[1] = error_de_quarto(buf, texto)
        if texto:match("^error: ") and not texto:find("os error") then
          errores[1].texto = texto:match("^error: ([^\n]+)")
        end
      end
      mostrar_errores(buf, errores, false) -- tinymist ya marca los errores en el texto
    end)
  )
end

-------------------------------------------------------------------------------
-- Teclas
-------------------------------------------------------------------------------

function M.previa(elegir)
  if cuadernos.es() then
    return cuadernos.previa()
  end
  local buf, tipo, archivo = preparar()
  if not buf then
    return
  end
  if tipo == "typst" then
    vim.cmd("TypstPreviewToggle")
  else
    previa_quarto(buf, archivo, elegir)
  end
end

function M.compilar(elegir, temporal)
  if cuadernos.es() then
    return cuadernos.ejecutar(temporal)
  end
  local buf, tipo, archivo = preparar()
  if not buf then
    return
  end
  if tipo == "typst" then
    compilar_typst(buf, archivo)
  else
    compilar_quarto(buf, archivo, elegir, temporal)
  end
end

-- Compila una vez con otro entorno, sin cambiar el del proyecto
function M.compilar_con()
  entornos.una_vez(vim.api.nvim_get_current_buf(), function(e)
    M.compilar(false, e)
  end)
end

-- Abre otra vez el último resultado, o la vista previa si está activa
function M.abrir_resultado()
  local p = previas[archivo_de(0)]
  local ruta = p and p.abierta or vim.b.documento_resultado
  if ruta then
    abrir(ruta)
  else
    avisar("Todavía no hay un resultado: compila con F8", vim.log.levels.WARN)
  end
end

-- Salida completa de la última compilación
function M.registro()
  local texto = registros[archivo_de(0)]
  if not texto then
    return avisar("Todavía no hay un registro de este documento", vim.log.levels.WARN)
  end
  vim.cmd("botright 15new")
  vim.bo.buftype, vim.bo.bufhidden, vim.bo.swapfile = "nofile", "wipe", false
  vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(texto, "\n", { plain = true }))
  vim.bo.modifiable = false
  vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = true })
  vim.cmd("normal! G")
end

function M.setup()
  local map = vim.keymap.set
  map({ "n", "i" }, "<F7>", function()
    M.previa()
  end, { desc = "Vista previa interactiva: clic vuelve al código (F7)" })
  map({ "n", "i" }, "<F8>", function()
    M.compilar()
  end, { desc = "Compilar el archivo final, sin clic al código (F8) o ejecutar cuaderno" })

  local grupo = vim.api.nvim_create_augroup("documentos", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = grupo,
    pattern = { "quarto", "rmd", "typst" },
    callback = function(ev)
      local function tecla(t, f, desc)
        map("n", t, f, { buffer = ev.buf, desc = desc })
      end
      tecla("<leader>qv", function()
        M.previa()
      end, ev.match == "typst" and "Vista previa Typst: clic salta al código (F7)" or "Vista previa HTML: clic lleva al código (F7)")
      local es_cuaderno = cuadernos.es(ev.buf)
      tecla("<leader>qk", function()
        M.compilar()
      end, es_cuaderno and "Ejecutar todas las celdas (F8)" or (ev.match == "typst" and "Compilar PDF Typst (F7 abre vista enlazada al fuente)" or "Compilar el archivo final (F8); clic al código: F7"))
      tecla("<leader>qu", M.abrir_resultado, "Abrir el último resultado")
      tecla("<leader>qj", M.registro, "Ver el registro de la compilación")
      if es_cuaderno then
        tecla("<leader>qF", cuadernos.pdf, "Exportar cuaderno a PDF")
      elseif ev.match ~= "typst" then
        tecla("<leader>qF", function()
          M.compilar(true)
        end, "Compilar en otro formato")

      end
      if ev.match ~= "typst" then
        tecla("<leader>qw", M.compilar_con, "Compilar una vez con otro entorno")
      end
    end,
  })

  -- Al guardar con la vista previa abierta, Quarto vuelve a compilar
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = grupo,
    callback = function(ev)
      local p = previas[archivo_de(ev.buf)]
      if p and p.abierta then
        p.texto, p.inicio = "", vim.uv.hrtime()
        avisar(("Actualizando %s…"):format(vim.fs.basename(archivo_de(ev.buf))))
      end
    end,
  })

  vim.api.nvim_create_autocmd("BufDelete", {
    group = grupo,
    callback = function(ev)
      local archivo = archivo_de(ev.buf)
      local p = previas[archivo]
      if p then
        previas[archivo] = nil
        cerrar_proceso(p.proceso)
        vista_fuente.cerrar(p.token)
      end
    end,
  })

  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = grupo,
    callback = function()
      for _, p in pairs(previas) do
        cerrar_proceso(p.proceso, true)
        vista_fuente.cerrar(p.token)
      end
      for _, proceso in pairs(compilando) do
        cerrar_proceso(proceso, true)
      end
    end,
  })
end

return M
