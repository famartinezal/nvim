-- Comunicación con Herdr: ejecutar sus órdenes y moverse entre paneles.
local M = {}

local function ejecutar(...)
  local ok, r = pcall(function(...)
    return vim.system({ vim.env.HERDR_BIN_PATH or "herdr", ... }, { text = true }):wait(5000)
  end, ...)
  return ok and r.code == 0 and (r.stdout or "") or nil
end

-- Ejecuta herdr y devuelve el campo "result" de su respuesta, o nil si falla
function M.herdr(...)
  local salida = ejecutar(...)
  if not salida then
    return nil
  end
  local leido, datos = pcall(vim.json.decode, salida)
  return leido and datos.result or {}
end

-- Texto visible de un panel
function M.leer(panel)
  return ejecutar("pane", "read", panel, "--source", "visible") or ""
end

function M.dentro()
  return vim.env.HERDR_ENV == "1" and (vim.env.HERDR_PANE_ID or "") ~= ""
end

-- Va a la ventana vecina de Neovim; si ya no hay más, pasa al panel vecino de Herdr
function M.mover(tecla, direccion)
  local antes = vim.api.nvim_get_current_win()
  vim.cmd.wincmd(tecla)
  if vim.api.nvim_get_current_win() == antes and M.dentro() then
    pcall(vim.system, { "herdr", "pane", "focus", "--direction", direccion, "--pane", vim.env.HERDR_PANE_ID })
  end
end

return M
