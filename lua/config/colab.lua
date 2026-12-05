-- Menú de Colab (Espacio C): terminal, archivos, estado, saldo y sesiones de Colab CLI.
-- Lo que pide iniciar sesión o gasta unidades (nueva sesión, terminal) se abre en un panel
-- de Herdr, para ver y responder lo que pregunte Colab. Nada se abre sin confirmar.
--
-- Los archivos de Colab se editan como "colab://sesion/content/archivo.py": se descargan,
-- se editan aquí y se suben al guardar. No se usa "colab edit", que en Windows abre un
-- archivo vacío (su archivo temporal queda bloqueado y la descarga falla sin avisar).
local entornos = require("config.entornos")
local h = require("config.herdr")
local rutas = require("config.rutas")

local M = {}

local carpeta = vim.fs.normalize(vim.fn.stdpath("cache") .. "/colab")

local function avisar(texto, nivel, dura)
  vim.notify(texto, nivel or vim.log.levels.INFO, {
    title = "Colab",
    id = "colab",
    timeout = dura and false or (nivel == vim.log.levels.ERROR and 10000 or 4000),
  })
end

local function limpiar(texto)
  return vim.trim(((texto or ""):gsub("\27%[[%d;]*%a", ""):gsub("\r", "")))
end

-- Ejecuta una orden de Colab CLI sin abrir un panel
local function colab(args, seguir, entrada)
  local orden = vim.list_extend(entornos.orden_colab(), args)
  vim.system(orden, { text = true, stdin = entrada }, vim.schedule_wrap(function(r)
    seguir(r.code == 0, limpiar(r.stdout), limpiar(r.stderr))
  end))
end

local function colab_espera(args)
  local r = vim.system(vim.list_extend(entornos.orden_colab(), args), { text = true }):wait(300000)
  return r.code == 0, limpiar(r.stdout), limpiar(r.stderr)
end

-- Orden para PowerShell, con cada argumento entre comillas
local function para_powershell(args)
  return "& " .. table.concat(vim.tbl_map(function(a)
    return "'" .. a:gsub("'", "''") .. "'"
  end, vim.list_extend(entornos.orden_colab(), args)), " ")
end

-- Abre un panel de Herdr a la derecha con una orden de Colab
local function en_panel(args, titulo)
  if not h.dentro() then
    return avisar("Neovim no está dentro de Herdr. En una terminal: " .. para_powershell(args), vim.log.levels.WARN)
  end
  local r = h.herdr("pane", "split", "--pane", vim.env.HERDR_PANE_ID, "--direction", "right", "--cwd", vim.fn.getcwd())
  if not (r and r.pane) then
    return avisar("Herdr no pudo abrir el panel", vim.log.levels.ERROR)
  end
  h.herdr("pane", "rename", r.pane.pane_id, titulo)
  h.herdr("pane", "run", r.pane.pane_id, para_powershell(args))
  return r.pane.pane_id
end

local function confirmar(pregunta, si, seguir)
  vim.ui.select({ si, "Cancelar" }, { prompt = pregunta }, function(r)
    if r == si then
      seguir()
    end
  end)
end

-------------------------------------------------------------------------------
-- Editar archivos de Colab
-------------------------------------------------------------------------------

local function partes(nombre)
  return nombre:match("^colab://([^/]+)(/.+)$")
end

local function temporal(sesion, remoto)
  vim.fn.mkdir(carpeta, "p")
  return ("%s/%s-%s"):format(carpeta, vim.fn.sha256(sesion .. remoto):sub(1, 10), vim.fs.basename(remoto))
end

local function leer_remoto(buf, nombre)
  local sesion, remoto = partes(nombre)
  if not sesion then
    return avisar("Ruta de Colab no válida: " .. nombre, vim.log.levels.ERROR)
  end
  local local_ = temporal(sesion, remoto)
  vim.fn.delete(local_)
  avisar(("Descargando %s de %s…"):format(remoto, sesion), nil, true)
  local ok, _, err = colab_espera({ "download", "-s", sesion, remoto, local_ })
  local lineas = {}
  if ok and vim.uv.fs_stat(local_) then
    lineas = vim.fn.readfile(local_)
    avisar(remoto .. " abierto. Al guardar se sube a Colab")
  elseif err:lower():find("not found") or err:find("404") then
    avisar(remoto .. " no existe todavía: se creará al guardar")
  else
    avisar("No se pudo descargar: " .. (err ~= "" and err or "sin respuesta"), vim.log.levels.ERROR)
    vim.bo[buf].readonly = true
  end
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lineas)
  vim.bo[buf].buftype = "acwrite"
  vim.bo[buf].swapfile = false
  vim.bo[buf].modified = false
  vim.bo[buf].filetype = vim.filetype.match({ filename = remoto, buf = buf }) or ""
end

local function guardar_remoto(buf, nombre)
  local sesion, remoto = partes(nombre)
  local local_ = temporal(sesion, remoto)
  vim.fn.writefile(vim.api.nvim_buf_get_lines(buf, 0, -1, false), local_)
  avisar(("Subiendo %s a %s…"):format(remoto, sesion), nil, true)
  local ok, _, err = colab_espera({ "upload", "-s", sesion, local_, remoto })
  if not ok then
    return avisar("No se subió: " .. err, vim.log.levels.ERROR)
  end
  vim.bo[buf].modified = false
  avisar(remoto .. " guardado en Colab")
end

-------------------------------------------------------------------------------
-- Acciones
-------------------------------------------------------------------------------

local function archivos(sesion, ruta)
  ruta = ruta or "/content"
  colab({ "ls", "-s", sesion, ruta }, function(ok, salida, err)
    if not ok then
      return avisar("No se pudo listar " .. ruta .. ": " .. err, vim.log.levels.ERROR)
    end
    local items = {}
    if ruta ~= "/" then
      items[1] = { nombre = "..", ruta = vim.fs.dirname(ruta), carpeta = true }
    end
    for l in salida:gmatch("[^\n]+") do
      local n = vim.trim(l)
      if n ~= "" and not n:match("^%[colab%]") then
        local es_carpeta = n:match("/$") ~= nil
        n = n:gsub("/$", "")
        items[#items + 1] = { nombre = n, ruta = (ruta:gsub("/$", "")) .. "/" .. vim.fs.basename(n), carpeta = es_carpeta }
      end
    end
    vim.ui.select(items, {
      prompt = ("%s:%s"):format(sesion, ruta),
      format_item = function(i)
        return (i.carpeta and "📁 " or "   ") .. i.nombre
      end,
    }, function(i)
      if not i then
        return
      elseif i.carpeta then
        return archivos(sesion, i.ruta)
      end
      vim.ui.select({ "Abrir para editar", "Descargar a esta carpeta" }, { prompt = i.ruta }, function(r)
        if r == "Abrir para editar" then
          vim.cmd.edit(vim.fn.fnameescape("colab://" .. sesion .. i.ruta))
        elseif r then
          local destino = vim.fs.normalize(vim.fn.expand("%:p:h")) .. "/" .. vim.fs.basename(i.ruta)
          if vim.uv.fs_stat(destino) then
            return avisar(destino .. " ya existe: no se sobrescribe", vim.log.levels.WARN)
          end
          colab({ "download", "-s", sesion, i.ruta, destino }, function(ok2, _, err2)
            avisar(ok2 and ("Descargado en " .. destino) or ("No se pudo descargar: " .. err2), ok2 and nil or vim.log.levels.ERROR)
          end)
        end
      end)
    end)
  end)
end

local function subir_actual(sesion)
  local archivo = vim.api.nvim_buf_get_name(0)
  if archivo == "" or not vim.uv.fs_stat(archivo) then
    return avisar("Guarda primero el archivo", vim.log.levels.WARN)
  end
  if rutas.es_privado(archivo) then
    return avisar("Este archivo está en una carpeta privada de la bóveda: no se sube", vim.log.levels.WARN)
  end
  local destino = "/content/" .. vim.fs.basename(archivo)
  confirmar(
    ("¿Subir %s a Colab (%s)? Sale del equipo: sin datos de productores ni costos internos"):format(vim.fs.basename(archivo), sesion),
    "Subir",
    function()
      vim.cmd("silent update")
      colab({ "upload", "-s", sesion, archivo, destino }, function(ok, _, err)
        avisar(ok and ("Subido a " .. destino) or ("No se subió: " .. err), ok and nil or vim.log.levels.ERROR)
      end)
    end
  )
end

local function nueva_sesion()
  vim.ui.input({ prompt = "Nombre de la sesión: ", default = "geo" }, function(nombre)
    if not nombre or not nombre:match("^[%w_-]+$") then
      return nombre and avisar("Usa solo letras, números, - y _", vim.log.levels.WARN)
    end
    local tipos = { "CPU (lo más barato)", "GPU T4", "GPU L4", "GPU A100" }
    vim.ui.select(tipos, { prompt = "Máquina" }, function(t)
      if not t then
        return
      end
      local args = { "new", "-s", nombre }
      local gpu = t:match("GPU (%w+)")
      if gpu then
        vim.list_extend(args, { "--gpu", gpu })
      end
      confirmar(
        ("La máquina %s gasta unidades de cómputo hasta que la detengas (Espacio C d)"):format(t),
        "Abrir la sesión",
        function()
          en_panel(args, "Colab " .. nombre)
          avisar("Cuando termine, elígela con F9 para enviarle código")
        end
      )
    end)
  end)
end

-- Sesión a la que se aplican las acciones: la elegida con F9 o la única que haya
local function con_sesion(seguir)
  local sesiones = entornos.sesiones_colab()
  if #sesiones == 0 then
    return avisar("No hay sesiones de Colab. Abre una con Espacio C n", vim.log.levels.WARN)
  end
  local actual = entornos.de("python", 0)
  if actual and actual.gestor == "Colab" then
    return seguir(actual.sesion)
  end
  if #sesiones == 1 then
    return seguir(sesiones[1].sesion)
  end
  vim.ui.select(sesiones, {
    prompt = "Sesión de Colab",
    format_item = function(s)
      return s.sesion .. "  ·  " .. s.detalle
    end,
  }, function(s)
    if s then
      seguir(s.sesion)
    end
  end)
end

local function mostrar(titulo)
  return function(ok, salida, err)
    avisar(titulo .. "\n" .. (ok and salida or err), ok and nil or vim.log.levels.ERROR)
  end
end

M.acciones = {
  {
    "t",
    "Terminal en la máquina (ssh)",
    function(s)
      en_panel({ "ssh", "-s", s }, "Colab ssh " .. s)
    end,
  },
  { "f", "Archivos de /content", archivos },
  { "u", "Subir el archivo actual", subir_actual },
  {
    "i",
    "Instalar paquetes",
    function(s)
      vim.ui.input({ prompt = "Paquetes (separados por espacios): " }, function(p)
        if p and vim.trim(p) ~= "" then
          avisar("Instalando en " .. s .. "…", nil, true)
          colab(vim.list_extend({ "install", "-s", s }, vim.split(vim.trim(p), "%s+")), mostrar("Instalación"))
        end
      end)
    end,
  },
  {
    "e",
    "Estado de la sesión",
    function(s)
      colab({ "status", "-s", s }, mostrar("Estado de " .. s))
    end,
  },
  {
    "w",
    "Abrir en el navegador",
    function(s)
      colab({ "url", "-s", s, "--open" }, function(ok, _, err)
        if not ok then
          avisar(err, vim.log.levels.ERROR)
        end
      end)
    end,
  },
  {
    "l",
    "Guardar lo ejecutado como cuaderno",
    function(s)
      local destino = vim.fs.normalize(vim.fn.getcwd()) .. "/colab-" .. s .. ".ipynb"
      if vim.uv.fs_stat(destino) then
        return avisar(destino .. " ya existe: no se sobrescribe", vim.log.levels.WARN)
      end
      colab({ "log", "-s", s, "-o", destino }, function(ok, _, err)
        avisar(ok and ("Guardado en " .. destino) or err, ok and nil or vim.log.levels.ERROR)
      end)
    end,
  },
  {
    "d",
    "Detener la sesión",
    function(s)
      confirmar(("¿Detener %s? Se borra todo lo que no hayas descargado"):format(s), "Detener", function()
        avisar("Deteniendo " .. s .. "…", nil, true)
        colab({ "stop", "-s", s }, function(ok, salida, err)
          avisar(ok and ("Sesión " .. s .. " detenida") or err, ok and nil or vim.log.levels.ERROR)
          vim.cmd("redrawstatus!")
        end)
      end)
    end,
  },
}

local generales = {
  { "n", "Nueva sesión", nueva_sesion },
  {
    "s",
    "Uso y saldo de unidades",
    function()
      colab({ "usage" }, mostrar("Uso de Colab"))
    end,
  },
  {
    "a",
    "Sesiones activas",
    function()
      colab({ "sessions" }, mostrar("Sesiones"))
    end,
  },
}

function M.menu()
  local items = vim.list_extend(vim.deepcopy(generales), M.acciones)
  vim.ui.select(items, {
    prompt = "Colab",
    format_item = function(a)
      return a[1] .. "  " .. a[2]
    end,
  }, function(a)
    if not a then
      return
    end
    for _, g in ipairs(generales) do
      if g[1] == a[1] then
        return a[3]()
      end
    end
    con_sesion(a[3])
  end)
end

function M.setup()
  local map = vim.keymap.set
  map("n", "<leader>CC", M.menu, { desc = "Menú de Colab" })
  map("n", "<leader>Cn", nueva_sesion, { desc = "Nueva sesión" })
  map("n", "<leader>Cs", generales[2][3], { desc = "Uso y saldo" })
  map("n", "<leader>Ca", generales[3][3], { desc = "Sesiones activas" })
  for _, a in ipairs(M.acciones) do
    map("n", "<leader>C" .. a[1], function()
      con_sesion(a[3])
    end, { desc = a[2] })
  end
  vim.api.nvim_create_user_command("Colab", M.menu, { desc = "Menú de Colab" })

  local grupo = vim.api.nvim_create_augroup("colab", { clear = true })
  vim.api.nvim_create_autocmd("BufReadCmd", {
    group = grupo,
    pattern = "colab://*",
    callback = function(ev)
      leer_remoto(ev.buf, ev.match)
    end,
  })
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    group = grupo,
    pattern = "colab://*",
    callback = function(ev)
      guardar_remoto(ev.buf, ev.match)
    end,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = grupo,
    callback = function()
      vim.fn.delete(carpeta, "rf")
    end,
  })
end

return M
