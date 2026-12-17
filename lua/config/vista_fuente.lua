local M = {}

local uv = vim.uv
local servidor
local puerto
local sesiones = {}

local function responder(cliente, estado)
  local razon = estado == 204 and "No Content" or "Not Found"
  local respuesta = ("HTTP/1.1 %d %s\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Private-Network: true\r\nCache-Control: no-store\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"):format(estado, razon)
  pcall(cliente.write, cliente, respuesta, function()
    pcall(cliente.shutdown, cliente, function()
      pcall(cliente.close, cliente)
    end)
  end)
end

local function posicionar(sesion, linea)
  vim.schedule(function()
    local buf = sesion.buf
    if not vim.api.nvim_buf_is_valid(buf) then
      buf = vim.fn.bufnr(sesion.archivo)
      if buf == -1 then
        vim.cmd("edit " .. vim.fn.fnameescape(sesion.archivo))
        buf = vim.api.nvim_get_current_buf()
      else
        vim.fn.bufload(buf)
      end
    end
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local ventana = vim.fn.bufwinid(buf)
    if ventana == -1 then
      ventana = vim.api.nvim_get_current_win()
      vim.api.nvim_win_set_buf(ventana, buf)
    else
      vim.api.nvim_set_current_win(ventana)
    end
    local total = vim.api.nvim_buf_line_count(buf)
    linea = math.max(1, math.min(linea, total))
    vim.api.nvim_win_set_cursor(ventana, { linea, 0 })
    pcall(vim.cmd, "normal! zv")
    pcall(vim.cmd, "normal! zz")
    -- Al volver del navegador se espera estar en modo normal, no escribiendo en la línea
    if vim.api.nvim_get_mode().mode:match("^[iR]") then
      vim.cmd.stopinsert()
    end
    require("config.traer_al_frente").todo()
  end)
end

local function procesar(cliente, solicitud)
  local metodo, ruta = solicitud:match("^([A-Z]+) ([^ ]+)")
  if metodo == "OPTIONS" then return responder(cliente, 204) end
  if metodo ~= "GET" then return responder(cliente, 404) end
  local token, numero
  if ruta then
    token, numero = ruta:match("^/jump/([a-f0-9]+)/(%d+)")
  end
  local sesion = token and sesiones[token]
  local linea = tonumber(numero)
  if sesion and linea and linea > 0 then
    posicionar(sesion, linea)
    return responder(cliente, 204)
  end
  responder(cliente, 404)
end

local function iniciar()
  if servidor and not servidor:is_closing() then return true end
  servidor = uv.new_tcp()
  local ok, err = servidor:bind("127.0.0.1", 0)
  if not ok then
    servidor:close()
    servidor = nil
    return nil, err
  end
  ok, err = servidor:listen(64, function(error)
    if error then return end
    local cliente = uv.new_tcp()
    servidor:accept(cliente)
    local recibido = ""
    cliente:read_start(function(read_error, datos)
      if read_error or not datos then
        if not cliente:is_closing() then cliente:close() end
        return
      end
      recibido = recibido .. datos
      if #recibido > 4096 then
        cliente:read_stop()
        return responder(cliente, 404)
      end
      if recibido:find("\r\n\r\n", 1, true) then
        cliente:read_stop()
        procesar(cliente, recibido)
      end
    end)
  end)
  if not ok then
    servidor:close()
    servidor = nil
    return nil, err
  end
  puerto = servidor:getsockname().port
  return true
end

function M.nueva(buf, archivo)
  local ok, err = iniciar()
  if not ok then return nil, nil, err end
  local aleatorio = uv.random(32)
  local hexadecimal = {}
  for i = 1, #aleatorio do
    hexadecimal[i] = ("%02x"):format(aleatorio:byte(i))
  end
  local token = table.concat(hexadecimal)
  sesiones[token] = { buf = buf, archivo = vim.fs.normalize(archivo) }
  return puerto, token
end

function M.cerrar(token)
  if token then sesiones[token] = nil end
  if next(sesiones) == nil and servidor and not servidor:is_closing() then
    servidor:close()
    servidor, puerto = nil, nil
  end
end

return M
