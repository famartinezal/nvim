-- Elegir con qué entorno se ejecuta y se compila: uv, Pixi, rv, renv, venv, las versiones
-- de R instaladas o una sesión de Colab. F9 abre la lista. La elección se recuerda por
-- proyecto y la usan la consola, Quarto, los cuadernos, pyright y el depurador.
--
-- Si no se elige nada, se usa el entorno del proyecto y, si no tiene, el de documentos.
local rutas = require("config.rutas")

local M = {}

local win = rutas.es_windows
local general = vim.fs.normalize("~/entornos")
local guardado = vim.fs.normalize(vim.fn.stdpath("data") .. "/entornos.json")
local pixi_info = {} -- respuesta de "pixi info", por archivo y fecha
local pixi_variables = {} -- activación de cada entorno de Pixi
local instalando = {}

local function avisar(texto, nivel, dura)
  vim.notify(texto, nivel or vim.log.levels.INFO, {
    title = "Entorno",
    id = "entornos",
    timeout = dura and false or (nivel == vim.log.levels.ERROR and 10000 or 3000),
  })
end

local function existe(ruta)
  return ruta and vim.uv.fs_stat(ruta) ~= nil
end

local function leer(ruta)
  local f = ruta and io.open(ruta, "r")
  if not f then
    return nil
  end
  local t = f:read("*a")
  f:close()
  return t
end

local function nativa(ruta)
  return win and (ruta:gsub("/", string.char(92))) or ruta
end

local function base(ruta)
  return vim.fs.basename(vim.fs.normalize(ruta))
end

-- Carpeta donde está el archivo. Sin archivo, la carpeta de trabajo.
local function carpeta_de(buf)
  local archivo = vim.api.nvim_buf_get_name(buf or 0)
  return vim.fs.normalize(archivo ~= "" and vim.fs.dirname(archivo) or vim.fn.getcwd())
end

local function hacia_arriba(carpeta)
  local lista = { carpeta }
  for superior in vim.fs.parents(carpeta) do
    lista[#lista + 1] = superior
  end
  return lista
end

local function en_onedrive(ruta)
  return vim.fs.normalize(ruta):lower():find("/onedrive", 1, true) ~= nil
end

-- Los entornos de proyectos que están en OneDrive se crean en ~/entornos, para que sus
-- miles de archivos no se suban a la nube
local function carpeta_externa(raiz)
  return ("%s/%s-%s"):format(general, base(raiz), vim.fn.sha256(raiz:lower()):sub(1, 6))
end

-------------------------------------------------------------------------------
-- Reconocer entornos
-------------------------------------------------------------------------------

local function python_en(prefijo)
  for _, p in ipairs(win and { "/Scripts/python.exe", "/python.exe" } or { "/bin/python" }) do
    if existe(prefijo .. p) then
      return prefijo .. p
    end
  end
end

-- Carpeta con R.exe y Rscript.exe
local function r_en(prefijo)
  for _, p in ipairs(win and { "/lib/R/bin/x64", "/bin/x64", "/bin" } or { "/bin" }) do
    if existe(prefijo .. p .. (win and "/Rscript.exe" or "/Rscript")) then
      return prefijo .. p
    end
  end
end

local function de_venv(prefijo, raiz)
  local cfg = leer(prefijo .. "/pyvenv.cfg")
  local python = cfg and python_en(prefijo)
  if not python then
    return nil
  end
  return {
    id = "venv|" .. prefijo,
    gestor = cfg:match("\nuv = ") and "uv" or "venv",
    nombre = base(raiz),
    raiz = raiz,
    prefijo = prefijo,
    python = python,
    version_python = cfg:match("version_info = (%d+%.%d+)") or cfg:match("version = (%d+%.%d+)"),
  }
end

-- Proyecto de uv cuyo entorno todavía no se ha creado, o está fuera de OneDrive
local function de_uv(raiz)
  local texto = leer(raiz .. "/pyproject.toml")
  if not texto or existe(raiz .. "/.venv/pyvenv.cfg") then
    return nil
  end
  if not existe(raiz .. "/uv.lock") and (texto:find("[tool.pixi", 1, true) or not texto:find("[project]", 1, true)) then
    return nil
  end
  local externa = carpeta_externa(raiz)
  if existe(externa .. "/pyvenv.cfg") then
    return de_venv(externa, raiz)
  end
  local orden = { "uv", "sync", "--project", raiz }
  if existe(raiz .. "/uv.lock") then
    orden[#orden + 1] = "--frozen"
  end
  local destino = en_onedrive(raiz) and externa or (raiz .. "/.venv")
  return {
    id = "venv|" .. destino,
    gestor = "uv",
    nombre = base(raiz),
    raiz = raiz,
    prefijo = destino,
    falta = true,
    ofrece = { python = true },
    crear = { orden = orden, env = { UV_PROJECT_ENVIRONMENT = nativa(destino) } },
  }
end

local function version_conda(prefijo, paquete)
  for _, f in ipairs(vim.fn.glob(prefijo .. "/conda-meta/" .. paquete .. "-*.json", true, true)) do
    local v = base(f):match("^" .. vim.pesc(paquete) .. "%-(%d+%.%d+)")
    if v then
      return v
    end
  end
end

local function de_pixi_instalado(prefijo, raiz, manifiesto, nombre)
  local python, r = python_en(prefijo), r_en(prefijo)
  if not python and not r then
    return nil
  end
  return {
    id = "pixi|" .. prefijo,
    gestor = "Pixi",
    nombre = nombre == "default" and base(raiz) or (nombre .. " de " .. base(raiz)),
    raiz = raiz,
    manifiesto = manifiesto,
    ambiente = nombre,
    prefijo = prefijo,
    python = python,
    version_python = python and version_conda(prefijo, "python"),
    r = r,
    version_r = r and version_conda(prefijo, "r-base"),
  }
end

local function manifiesto_pixi(carpeta)
  if existe(carpeta .. "/pixi.toml") then
    return carpeta .. "/pixi.toml"
  end
  local texto = leer(carpeta .. "/pyproject.toml")
  return texto and texto:find("[tool.pixi", 1, true) and (carpeta .. "/pyproject.toml") or nil
end

-- Entornos de Pixi ya instalados: se buscan en el disco, sin llamar a pixi
local function pixi_instalados(raiz)
  local manifiesto = manifiesto_pixi(raiz)
  if not manifiesto then
    return {}
  end
  local lista = {}
  for _, lugar in ipairs({ raiz, carpeta_externa(raiz) }) do
    for _, prefijo in ipairs(vim.fn.glob(lugar .. "/.pixi/envs/*", true, true)) do
      prefijo = vim.fs.normalize(prefijo)
      local e = de_pixi_instalado(prefijo, raiz, lugar .. "/" .. base(manifiesto), base(prefijo))
      if e then
        -- El entorno "default" va primero
        table.insert(lista, e.ambiente == "default" and 1 or #lista + 1, e)
      end
    end
  end
  return lista
end

-- Todos los entornos que define un proyecto de Pixi, instalados o no
local function pixi_todos(raiz)
  local manifiesto = manifiesto_pixi(raiz)
  if not manifiesto then
    return {}
  end
  local lista = pixi_instalados(raiz)
  local hay = {}
  for _, e in ipairs(lista) do
    hay[e.ambiente] = true
  end
  local fecha = vim.uv.fs_stat(manifiesto).mtime.sec
  local clave = manifiesto .. fecha
  if not pixi_info[clave] then
    local ok, r = pcall(function()
      return vim.system({ "pixi", "info", "--json", "--manifest-path", manifiesto }, { text = true }):wait(15000)
    end)
    local ok2, datos = pcall(vim.json.decode, ok and r.stdout or "")
    pixi_info[clave] = ok2 and datos.environments_info or {}
  end
  for _, d in ipairs(pixi_info[clave]) do
    if not hay[d.name] then
      local plataformas, sirve = {}, false
      for _, p in ipairs(d.platforms or {}) do
        local nombre = type(p) == "table" and (p.subdir or p.name) or p
        plataformas[#plataformas + 1] = nombre
        sirve = sirve or nombre == (win and "win-64" or "linux-64")
      end
      local ofrece = {}
      for _, dep in ipairs(d.dependencies or {}) do
        ofrece.python = ofrece.python or dep == "python" or nil
        ofrece.r = ofrece.r or dep == "r-base" or nil
      end
      -- En OneDrive, el proyecto se copia a ~/entornos y se instala allá
      local lugar = en_onedrive(raiz) and carpeta_externa(raiz) or raiz
      local copia = lugar .. "/" .. base(manifiesto)
      local orden = { "pixi", "install", "--environment", d.name, "--manifest-path", copia }
      if existe(raiz .. "/pixi.lock") then
        orden[#orden + 1] = "--frozen"
      end
      lista[#lista + 1] = {
        id = "pixi|" .. lugar .. "/.pixi/envs/" .. d.name,
        gestor = "Pixi",
        nombre = d.name == "default" and base(raiz) or (d.name .. " de " .. base(raiz)),
        raiz = raiz,
        manifiesto = copia,
        ambiente = d.name,
        prefijo = lugar .. "/.pixi/envs/" .. d.name,
        falta = true,
        ofrece = next(ofrece) and ofrece or { python = true, r = true },
        otra_plataforma = not sirve and table.concat(plataformas, ", ") or nil,
        crear = {
          orden = orden,
          copiar = lugar ~= raiz and { manifiesto, raiz .. "/pixi.lock" } or nil,
          destino = lugar,
        },
      }
    end
  end
  return lista
end

-- Versiones de R instaladas, de la más nueva a la más vieja
local function r_instalados()
  local lista = {}
  for _, c in ipairs(win and vim.fn.glob("C:/Program Files/R/R-*", true, true) or {}) do
    c = vim.fs.normalize(c)
    local version = c:match("R%-(%d+%.%d+%.%d+)$")
    local r = version and r_en(c)
    if r then
      lista[#lista + 1] =
        { id = "R|" .. c, gestor = "R", nombre = version, version_r = version, prefijo = c, r = r, general = true }
    end
  end
  table.sort(lista, function(a, b)
    return vim.version.gt(a.nombre, b.nombre)
  end)
  return lista
end

-- R instalado que sirve para un proyecto que pide "4.6" o "4.6.1"
local function r_para(version)
  for _, e in ipairs(r_instalados()) do
    if e.nombre == version or vim.startswith(e.nombre, version .. ".") then
      return e
    end
  end
end

local function hay_paquetes(carpeta)
  return existe(carpeta) and vim.fn.glob(carpeta .. "/*/DESCRIPTION", true, true)[1] ~= nil
end

local function de_rv(raiz)
  local texto = leer(raiz .. "/rproject.toml")
  if not texto then
    return nil
  end
  local version = texto:match('\n%s*r_version%s*=%s*"([%d%.]+)"') or ""
  local r = r_para(version)
  local corta = version:match("^%d+%.%d+") or version
  local dentro, externa = raiz .. "/rv/library/" .. corta .. "/x86_64", carpeta_externa(raiz)
  local propia = texto:match('\n%s*library%s*=%s*"([^"]+)"')
  if propia then
    dentro = vim.fs.normalize(propia:match("^%a:") and propia or (raiz .. "/" .. propia))
  end
  local lib = hay_paquetes(externa) and externa
    or ((hay_paquetes(dentro) or propia or not en_onedrive(raiz)) and dentro)
    or externa
  local e = {
    id = "rv|" .. raiz,
    gestor = "rv",
    nombre = base(raiz),
    raiz = raiz,
    r = r and r.r,
    version_r = r and r.nombre or version,
    biblioteca = lib,
    externa = lib == externa,
  }
  if not r then
    e.problema = ("pide R %s, que no está instalado"):format(version)
  elseif not hay_paquetes(lib) then
    e.falta = true
    e.ofrece = { r = true }
    e.crear = {
      orden = { win and "rv.exe" or "rv", "sync" },
      carpeta = raiz,
      env = lib == externa and { RV_LIBRARY_DIR = lib } or nil,
    }
  end
  return e
end

local function de_renv(raiz)
  local texto = leer(raiz .. "/renv.lock")
  if not texto then
    return nil
  end
  local version = texto:match('"R"%s*:%s*{%s*"Version"%s*:%s*"([%d%.]+)"') or ""
  local r = r_para(version) or r_para(version:match("^%d+%.%d+") or "")
  local corta = version:match("^%d+%.%d+") or ""
  local lib = vim.fn.glob(raiz .. "/renv/library/*/R-" .. corta .. "/*", true, true)[1]
  return {
    id = "renv|" .. raiz,
    gestor = "renv",
    nombre = base(raiz),
    raiz = raiz,
    r = r and r.r,
    version_r = r and r.nombre or version,
    biblioteca = lib and vim.fs.normalize(lib),
    problema = not r and ("pide R %s, que no está instalado"):format(version)
      or not lib and "falta restaurarlo: abre R en el proyecto y ejecuta renv::restore()"
      or nil,
  }
end

-- Entornos definidos en una carpeta. Con "rapido" no se llama a pixi.
local function en_carpeta(c, rapido)
  local lista = {}
  local function agregar(e)
    if e then
      lista[#lista + 1] = e
    end
  end
  for _, n in ipairs({ ".venv", "venv", "env" }) do
    agregar(de_venv(c .. "/" .. n, c))
  end
  agregar(de_uv(c))
  vim.list_extend(lista, rapido and pixi_instalados(c) or pixi_todos(c))
  agregar(de_rv(c))
  agregar(de_renv(c))
  return lista
end

local function tiene(e, lang)
  if e.ofrece then
    return e.ofrece[lang] == true
  end
  return e[lang] ~= nil
end

local function sirve(e)
  return not e.falta and not e.problema and (existe(e.python) or existe(e.r) or e.gestor == "Colab")
end

-------------------------------------------------------------------------------
-- Colab: solo se ofrecen las sesiones que ya abriste con "colab new"
-------------------------------------------------------------------------------

-- Versión fija: la 1.0 cambiará el inicio de sesión. Para actualizar, cambiar aquí y en
-- scripts/colab_puente.py.
M.version_colab = "0.8.1"

function M.orden_colab()
  return { "uvx", "--quiet", "--python", "3.12", "--from", "google-colab-cli==" .. M.version_colab, "colab" }
end

function M.sesiones_colab()
  local ok, datos = pcall(vim.json.decode, leer(vim.fs.normalize("~/.config/colab-cli/sessions.json")) or "{}")
  local lista = {}
  for nombre, s in pairs(ok and type(datos) == "table" and datos or {}) do
    lista[#lista + 1] = {
      id = "colab|" .. nombre,
      gestor = "Colab",
      nombre = nombre,
      sesion = nombre,
      ofrece = { python = true },
      detalle = type(s) == "table" and s.accelerator ~= "NONE" and s.accelerator or "CPU",
    }
  end
  return lista
end

-------------------------------------------------------------------------------
-- Qué entorno corresponde a un archivo
-------------------------------------------------------------------------------

local function elecciones()
  local ok, datos = pcall(vim.json.decode, leer(guardado) or "{}")
  return ok and type(datos) == "table" and datos or {}
end

local function guardar(datos)
  vim.fn.writefile({ vim.json.encode(datos) }, guardado)
end

-- Carpeta a la que se asocia la elección: la raíz del proyecto o la del archivo
local function proyecto(buf)
  return (rutas.carpetas_de(buf))
end

local function elegido(lang, buf)
  local datos = elecciones()
  for _, c in ipairs(hacia_arriba(carpeta_de(buf))) do
    local e = datos[c:lower()] and datos[c:lower()][lang]
    if e then
      if e.gestor == "Colab" then
        for _, s in ipairs(M.sesiones_colab()) do
          if s.id == e.id then
            return s
          end
        end
        return nil
      end
      return existe(e[lang]) and e or nil
    end
  end
end

local function general_python()
  local e = de_venv(vim.fs.normalize(general .. "/documentos/.venv"), general .. "/documentos")
  if e then
    e.general = true
    return e
  end
  local py = vim.fs.normalize(rutas.python())
  return { id = "python|" .. py, gestor = "Python", nombre = "del equipo", python = py, general = true }
end

local function general_r()
  local exe = vim.fn.exepath("Rscript")
  local carpeta = exe ~= "" and vim.fs.normalize(vim.fs.dirname(exe))
  for _, e in ipairs(r_instalados()) do
    if not carpeta or vim.startswith(carpeta:lower(), e.prefijo:lower() .. "/") then
      return e
    end
  end
end

-- El del proyecto, el que esté activado o el general
local function automatico(lang, buf)
  for _, c in ipairs(hacia_arriba(carpeta_de(buf))) do
    for _, e in ipairs(en_carpeta(c, true)) do
      if sirve(e) and tiene(e, lang) then
        return e
      end
    end
  end
  if lang == "r" then
    return general_r()
  end
  if (vim.env.VIRTUAL_ENV or "") ~= "" then
    local activo = vim.fs.normalize(vim.env.VIRTUAL_ENV)
    local e = de_venv(activo, vim.fs.dirname(activo))
    if e then
      return e
    end
  end
  return general_python()
end

-- Entorno de un lenguaje para un archivo. El segundo valor dice si se eligió a mano.
-- "temporal" reemplaza la elección una sola vez.
function M.de(lang, buf, temporal)
  if temporal and tiene(temporal, lang) then
    return temporal, true
  end
  local e = elegido(lang, buf)
  if e then
    return e, true
  end
  return automatico(lang, buf), false
end

function M.python_de(buf)
  local e = M.de("python", buf)
  return e and e.python or general_python().python
end

-------------------------------------------------------------------------------
-- Variables que activan un entorno
-------------------------------------------------------------------------------

-- PostgreSQL define PROJ_LIB y GDAL_DATA para todo el equipo, y con ellas rasterio y
-- pyproj no encuentran los sistemas de coordenadas
M.sobran = { "PROJ_LIB", "PROJ_DATA", "GDAL_DATA", "GDAL_DRIVER_PATH" }

local function activar_pixi(e)
  if not pixi_variables[e.prefijo] then
    local r = vim
      .system({
        "pixi", "shell-hook", "--json", "--frozen", "--no-install",
        "--environment", e.ambiente, "--manifest-path", e.manifiesto,
      }, { text = true })
      :wait(20000)
    local ok, datos = pcall(vim.json.decode, r.stdout or "")
    if not ok or not datos.environment_variables then
      avisar("Pixi no pudo activar " .. e.nombre .. ":\n" .. vim.trim(r.stderr or ""), vim.log.levels.ERROR)
      return {}
    end
    local v, propio = {}, e.prefijo:lower()
    for k, valor in pairs(datos.environment_variables) do
      if k:upper() == "PATH" then
        -- Solo las carpetas del entorno: el resto del PATH ya está
        v.ruta = vim.tbl_filter(function(p)
          return vim.startswith(vim.fs.normalize(p):lower(), propio)
        end, vim.split(valor, win and ";" or ":", { plain = true }))
      elseif not k:match("^_") and k ~= "PIXI_PROMPT" and k ~= "PIXI_IN_SHELL" then
        v[k] = valor
      end
    end
    pixi_variables[e.prefijo] = v
  end
  return pixi_variables[e.prefijo]
end

-- Variables para ejecutar o compilar. "langs" limita los lenguajes (la consola usa uno).
function M.variables(buf, langs, temporal)
  local v, ruta = {}, {}
  local usados = {}
  for _, lang in ipairs(langs or { "python", "r" }) do
    local e, a_mano = M.de(lang, buf, temporal)
    if e and e.gestor ~= "Colab" then
      usados[lang] = e
      if e.gestor == "Pixi" then
        local p = activar_pixi(e)
        vim.list_extend(ruta, p.ruta or {})
        v = vim.tbl_extend("keep", v, p)
      elseif lang == "python" and e.prefijo and e.gestor ~= "Python" then
        ruta[#ruta + 1] = nativa(vim.fs.dirname(e.python))
        v.VIRTUAL_ENV = nativa(e.prefijo)
      end
      if lang == "python" then
        v.QUARTO_PYTHON = nativa(e.python)
        v.RETICULATE_PYTHON = (not a_mano and vim.env.RETICULATE_PYTHON) or nativa(e.python)
        v.PYTHONIOENCODING = "utf-8"
        if e.gestor ~= "Python" then
          v.PYTHONNOUSERSITE = "1" -- sin los paquetes sueltos del Python del equipo
        end
      elseif a_mano or not e.general then
        v.QUARTO_R = nativa(e.r)
        if e.gestor == "Pixi" then
          v.R_LIBS_USER = "NULL"
        elseif e.biblioteca then
          v.R_LIBS_USER = e.biblioteca
        end
        if e.externa then
          v.RV_LIBRARY_DIR = e.biblioteca
        end
        -- Si se eligió otro entorno, el .Rprofile del proyecto no debe cambiarlo
        local raiz = proyecto(buf)
        if e.gestor ~= "rv" or e.raiz:lower() ~= raiz:lower() then
          v.RV_NO_ACTIVATE = "1"
        end
        if e.gestor ~= "renv" or e.raiz:lower() ~= raiz:lower() then
          v.RENV_CONFIG_AUTOLOADER_ENABLED = "FALSE"
        end
      end
    end
  end
  v.ruta = nil
  if #ruta > 0 then
    v.PATH = table.concat(ruta, win and ";" or ":") .. (win and ";" or ":") .. vim.env.PATH
  end
  return v, usados
end

-- Entorno completo para vim.system: lo de Neovim, sin lo que sobra y con lo del entorno
function M.completo(v)
  local todo, quitar = {}, {}
  for _, k in ipairs(M.sobran) do
    quitar[k] = true
  end
  for k in pairs(v) do
    quitar[k:upper()] = true
  end
  for k, valor in pairs(vim.fn.environ()) do
    if not quitar[k:upper()] then
      todo[k] = valor
    end
  end
  return vim.tbl_extend("force", todo, v)
end

-- Si el Python no tiene Jupyter, uv lo agrega solo mientras se ejecuta la orden, sin
-- cambiar el proyecto. Devuelve lo que va antes de la orden y las variables que necesita.
function M.con_jupyter(e, modulos)
  if not e or not e.python or vim.fn.executable("uv") == 0 then
    return {}, {}
  end
  local faltan = vim.tbl_filter(function(m)
    return not rutas.tiene_modulo(e.python, m == "pyyaml" and "yaml" or m)
  end, modulos or { "ipykernel", "nbclient", "nbformat", "pyyaml" })
  if #faltan == 0 then
    return {}, {}
  end
  local orden, v = { "uv", "run", "--no-project", "--quiet" }, {}
  if e.gestor == "Pixi" or not e.prefijo then
    vim.list_extend(orden, { "--python", e.python })
    v.NV_PAQUETES = nativa(vim.fs.dirname(e.python) .. "/Lib/site-packages")
  end
  for _, m in ipairs(faltan) do
    vim.list_extend(orden, { "--with", m })
  end
  vim.list_extend(orden, { "python", rutas.config .. "/scripts/con_jupyter.py" })
  return orden, v
end

-------------------------------------------------------------------------------
-- Lista para elegir
-------------------------------------------------------------------------------

-- Lenguajes del archivo: sirven para no mostrar entornos que no aplican
function M.lenguajes(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  local tipo = vim.bo[buf].filetype
  if tipo == "python" or tipo == "r" then
    return { tipo }
  end
  local vistos, lista = {}, {}
  if tipo == "quarto" or tipo == "rmd" then
    for _, b in ipairs(require("config.codigo").bloques(buf)) do
      if (b.lang == "r" or b.lang == "python") and not vistos[b.lang] then
        vistos[b.lang] = true
        lista[#lista + 1] = b.lang
      end
    end
  end
  return lista
end

-- Subcarpetas del proyecto con su propio entorno
local function cercanos(raiz)
  if vim.fn.executable("fd") == 0 or rutas.en_boveda(raiz .. "/x") then
    return {}
  end
  local tiene_marca = vim.fs.root(raiz, { ".git", "pixi.toml", "pyproject.toml", "rproject.toml", "renv.lock", "_quarto.yml" })
  if not tiene_marca then
    return {}
  end
  local r = vim
    .system({ "fd", "--max-depth", "4", "--max-results", "30", "--type", "f", "--absolute-path", "--exclude", ".pixi",
      "^(pixi\\.toml|rproject\\.toml|uv\\.lock|renv\\.lock)$", raiz }, { text = true })
    :wait(5000)
  local carpetas, vistas = {}, {}
  for f in (r.stdout or ""):gmatch("[^\r\n]+") do
    local c = vim.fs.normalize(vim.fs.dirname(vim.fs.normalize(f)))
    if not vistas[c] then
      vistas[c] = true
      carpetas[#carpetas + 1] = c
    end
  end
  return carpetas
end

local function etiqueta(e)
  local partes = {}
  if e.version_python then
    partes[#partes + 1] = "Python " .. e.version_python
  end
  if e.version_r then
    partes[#partes + 1] = "R " .. e.version_r
  end
  if e.detalle then
    partes[#partes + 1] = e.detalle
  end
  local estado = ""
  if e.problema then
    estado = "  (" .. e.problema .. ")"
  elseif e.otra_plataforma then
    estado = "  (solo para " .. e.otra_plataforma .. ")"
  elseif instalando[e.id] then
    estado = "  (instalando…)"
  elseif e.falta then
    estado = "  (se instala al elegirlo)"
  end
  return ("%-6s %s%s%s"):format(
    e.gestor,
    e.nombre,
    (#partes > 0 and e.gestor ~= "R") and "  ·  " .. table.concat(partes, ", ") or "",
    estado
  )
end

-- Todos los entornos que se pueden usar con los lenguajes del archivo
function M.candidatos(buf, langs)
  local lista, vistos = {}, {}
  local function agregar(e)
    if not e or vistos[e.id:lower()] then
      return
    end
    for _, l in ipairs(#langs > 0 and langs or { "python", "r" }) do
      if tiene(e, l) or (e.problema and l == "r") then
        vistos[e.id:lower()] = true
        lista[#lista + 1] = e
        return
      end
    end
  end
  local function carpeta(c)
    vim.tbl_map(agregar, en_carpeta(c))
  end
  vim.tbl_map(carpeta, hacia_arriba(carpeta_de(buf)))
  vim.tbl_map(carpeta, cercanos(proyecto(buf)))
  for _, c in ipairs(vim.fn.glob(general .. "/*", true, true)) do
    -- Las carpetas "nombre-abc123" son entornos de proyectos de OneDrive: salen con su proyecto
    if not c:match("%-%x%x%x%x%x%x$") then
      carpeta(vim.fs.normalize(c))
    end
  end
  vim.tbl_map(agregar, r_instalados())
  local py = vim.fs.normalize(rutas.python())
  agregar({ id = "python|" .. py, gestor = "Python", nombre = "del equipo", python = py, general = true })
  vim.tbl_map(agregar, M.sesiones_colab())
  -- Los que se han elegido en otros proyectos
  for _, de_proyecto in pairs(elecciones()) do
    for lang, e in pairs(de_proyecto) do
      if e.gestor ~= "Colab" and existe(e[lang]) then
        agregar(e)
      end
    end
  end
  return lista
end

-- Instala un entorno que está definido pero no creado
local function instalar(e, seguir)
  if instalando[e.id] then
    return avisar(e.nombre .. " ya se está instalando")
  end
  local c = e.crear
  if c.copiar then
    vim.fn.mkdir(c.destino, "p")
    for _, f in ipairs(c.copiar) do
      if existe(f) then
        vim.uv.fs_copyfile(f, c.destino .. "/" .. base(f))
      end
    end
  end
  instalando[e.id] = true
  avisar(("Instalando %s con %s… Puedes seguir trabajando"):format(e.nombre, e.gestor), nil, true)
  local salida = ""
  local function recibir(_, d)
    salida = salida .. (d or "")
  end
  local ok, err = pcall(vim.system, c.orden, {
    text = true,
    cwd = c.carpeta or e.raiz,
    env = c.env,
    stdout = recibir,
    stderr = recibir,
  }, vim.schedule_wrap(function(r)
    instalando[e.id] = nil
    if r.code ~= 0 then
      local limpia = vim.trim((salida:gsub("\27%[[%d;]*%a", "")))
      return avisar(("No se pudo instalar %s:\n%s"):format(e.nombre, limpia:sub(-700)), vim.log.levels.ERROR)
    end
    -- Se vuelve a leer, ya instalado
    for _, n in ipairs(en_carpeta(e.raiz)) do
      if n.id:lower() == e.id:lower() and sirve(n) then
        avisar(n.nombre .. " instalado")
        return seguir(n)
      end
    end
    avisar("Se instaló " .. e.nombre .. ", pero no se encontró R ni Python en él", vim.log.levels.ERROR)
  end))
  if not ok then
    instalando[e.id] = nil
    avisar("No se pudo ejecutar " .. c.orden[1] .. ": " .. tostring(err), vim.log.levels.ERROR)
  end
end

-- Muestra la lista. "con_automatico" agrega la opción de volver a lo normal.
local function elegir_de_lista(buf, titulo, con_automatico, seguir)
  local langs = M.lenguajes(buf)
  local actuales = {}
  for _, l in ipairs(#langs > 0 and langs or { "python", "r" }) do
    local e = M.de(l, buf)
    if e then
      actuales[e.id] = true
    end
  end
  local opciones = M.candidatos(buf, langs)
  if con_automatico then
    table.insert(opciones, 1, { automatico = true })
  end
  opciones[#opciones + 1] = { buscar = true }
  vim.ui.select(opciones, {
    prompt = titulo,
    format_item = function(e)
      if e.automatico then
        return "  Automático: el del proyecto o, si no tiene, el general"
      elseif e.buscar then
        return "  Usar el de otra carpeta…"
      end
      return (actuales[e.id] and "● " or "  ") .. etiqueta(e)
    end,
  }, function(e)
    if not e then
      return
    end
    if e.buscar then
      return vim.ui.input({ prompt = "Carpeta del proyecto: ", completion = "dir" }, function(c)
        if not c or c == "" then
          return
        end
        c = vim.fs.normalize(vim.trim(c):gsub('^"(.*)"$', "%1"))
        local hallados = en_carpeta(c)
        if #hallados == 0 then
          return avisar("En esa carpeta no hay un entorno de uv, Pixi, rv, renv ni venv", vim.log.levels.WARN)
        end
        vim.ui.select(hallados, { prompt = titulo, format_item = etiqueta }, function(h)
          if h then
            seguir(h, langs)
          end
        end)
      end)
    end
    seguir(e, langs)
  end)
end

-- Deja listo el entorno elegido: avisa si no sirve aquí o lo instala
local function dejar_listo(e, seguir)
  if e.problema then
    return avisar(("%s %s"):format(e.nombre, e.problema), vim.log.levels.WARN)
  elseif e.otra_plataforma then
    return avisar(
      ("%s solo está definido para %s. Para usarlo aquí, agrega win-64 a \"platforms\" en pixi.toml"):format(e.nombre, e.otra_plataforma),
      vim.log.levels.WARN
    )
  elseif e.falta then
    return instalar(e, seguir)
  end
  seguir(e)
end

local function refrescar()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    vim.b[b].entornos_estado = nil
  end
  for _, c in ipairs(vim.lsp.get_clients({ name = "pyright" })) do
    M.a_pyright(c)
  end
  vim.cmd("redrawstatus!")
end

-- F9: elegir el entorno de este proyecto
function M.elegir()
  local buf = vim.api.nvim_get_current_buf()
  local consola = require("config.consola")
  elegir_de_lista(buf, "Entorno para ejecutar y compilar", true, function(e, langs)
    local raiz = proyecto(buf):lower()
    local function aplicar(nuevo)
      if not vim.api.nvim_buf_is_valid(buf) then
        return
      end
      langs = #langs > 0 and langs or { "python", "r" }
      local antes = {}
      for _, l in ipairs(langs) do
        antes[l] = M.de(l, buf)
      end
      local datos = elecciones()
      local de_proyecto = datos[raiz] or {}
      for _, l in ipairs(langs) do
        if not nuevo then
          de_proyecto[l] = nil
        elseif tiene(nuevo, l) then
          de_proyecto[l] = nuevo
        end
      end
      datos[raiz] = next(de_proyecto) and de_proyecto or nil
      guardar(next(datos) and datos or vim.empty_dict())
      refrescar()
      avisar("Ahora se usa: " .. M.estado(buf))
      for _, l in ipairs(langs) do
        local ahora = M.de(l, buf)
        if antes[l] and ahora and antes[l].id ~= ahora.id then
          consola.cambio_de_entorno(l, antes[l], buf)
        end
      end
    end
    if e.automatico then
      aplicar(nil)
    else
      dejar_listo(e, aplicar)
    end
  end)
end

-- Elige un entorno para usarlo una sola vez, sin cambiar el del proyecto
function M.una_vez(buf, seguir)
  elegir_de_lista(buf, "Compilar esta vez con", false, function(e)
    if e.gestor == "Colab" and not require("config.cuadernos").es(buf) then
      return avisar("Los documentos de Quarto se compilan en este equipo, no en Colab", vim.log.levels.WARN)
    end
    dejar_listo(e, seguir)
  end)
end

-- Entornos del archivo, para la línea de estado. El punto indica que se eligió a mano.
function M.estado(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  if vim.b[buf].entornos_estado then
    return vim.b[buf].entornos_estado
  end
  local partes = {}
  for _, l in ipairs(M.lenguajes(buf)) do
    local e, a_mano = M.de(l, buf)
    if e then
      partes[#partes + 1] = ("%s: %s %s%s"):format(l == "r" and "R" or "Python", e.gestor, e.nombre, a_mano and " ●" or "")
    end
  end
  local texto = table.concat(partes, "  ")
  vim.b[buf].entornos_estado = texto
  return texto
end

-- Nombre corto, para el título del panel de la consola
function M.titulo(e)
  return e and ("%s %s"):format(e.gestor, e.nombre) or ""
end

-------------------------------------------------------------------------------
-- pyright y depurador
-------------------------------------------------------------------------------

function M.a_pyright(cliente)
  local buf = next(cliente.attached_buffers)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local python = nativa(M.python_de(buf))
  local ajustes = cliente.settings or {}
  if vim.tbl_get(ajustes, "python", "pythonPath") ~= python then
    cliente.settings = vim.tbl_deep_extend("force", ajustes, { python = { pythonPath = python } })
    cliente:notify("workspace/didChangeConfiguration", { settings = vim.NIL })
  end
end

function M.setup()
  vim.keymap.set("n", "<F9>", M.elegir, { desc = "Elegir entorno (uv, Pixi, rv…)" })
  vim.keymap.set("n", "<leader>ce", M.elegir, { desc = "Elegir entorno (F9)" })
  vim.api.nvim_create_user_command("Entorno", M.elegir, { desc = "Elegir entorno (uv, Pixi, rv…)" })

  local grupo = vim.api.nvim_create_augroup("entornos", { clear = true })
  vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "FileType" }, {
    group = grupo,
    callback = function(ev)
      vim.b[ev.buf].entornos_estado = nil
    end,
  })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = grupo,
    callback = function(ev)
      local cliente = vim.lsp.get_client_by_id(ev.data.client_id)
      if cliente and cliente.name == "pyright" then
        vim.schedule(function()
          M.a_pyright(cliente)
        end)
      end
    end,
  })
end

return M
