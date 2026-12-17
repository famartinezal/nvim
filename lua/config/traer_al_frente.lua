-- Trae al frente la ventana de Windows Terminal y, si Neovim corre en Herdr, enfoca su
-- pestaña. Lo usa el clic de la vista previa de Quarto (vista_fuente.lua): sin esto el
-- cursor saltaba a la línea pero el navegador se quedaba con el foco (2026-12-17).
--
-- Windows solo deja tomar el foco al proceso con el que el usuario interactuó por última
-- vez (aquí el navegador). Se usa el truco conocido de unir la cola de entrada a la de la
-- ventana activa (AttachThreadInput) antes de SetForegroundWindow. Si Windows lo niega
-- igual, la ventana solo parpadea en la barra de tareas.
local M = {}

local ffi_listo

local function preparar_ffi()
  if ffi_listo ~= nil then return ffi_listo end
  ffi_listo = false
  if vim.fn.has("win32") == 0 then return false end
  local ok, ffi = pcall(require, "ffi")
  if not ok then return false end
  -- pcall: cdef falla si el tipo ya existe (otro módulo o una recarga de este)
  pcall(ffi.cdef, [[
    void* FindWindowW(const uint16_t* clase, const uint16_t* titulo);
    void* GetForegroundWindow(void);
    unsigned long GetWindowThreadProcessId(void* ventana, unsigned long* proceso);
    unsigned long GetCurrentThreadId(void);
    int AttachThreadInput(unsigned long de, unsigned long a, int unir);
    int SetForegroundWindow(void* ventana);
    int BringWindowToTop(void* ventana);
    int ShowWindow(void* ventana, int modo);
    int IsIconic(void* ventana);
  ]])
  ffi_listo = ffi
  return ffi
end

local function ancho(texto)
  local ffi = ffi_listo
  local w = ffi.new("uint16_t[?]", #texto + 1)
  for i = 1, #texto do w[i - 1] = texto:byte(i) end
  return w
end

--- Pone delante la ventana de Windows Terminal. Devuelve true si quedó activa.
function M.ventana()
  local ffi = preparar_ffi()
  if not ffi then return false end
  local C = ffi.C
  local ok, resultado = pcall(function()
    local ventana = C.FindWindowW(ancho("CASCADIA_HOSTING_WINDOW_CLASS"), nil)
    if ventana == nil then return false end
    if C.IsIconic(ventana) ~= 0 then C.ShowWindow(ventana, 9) end -- SW_RESTORE
    local activa = C.GetForegroundWindow()
    if activa == ventana then return true end
    local propio = C.GetCurrentThreadId()
    local ajeno = activa ~= nil and C.GetWindowThreadProcessId(activa, nil) or 0
    local unido = ajeno ~= 0 and ajeno ~= propio and C.AttachThreadInput(propio, ajeno, 1) ~= 0
    C.BringWindowToTop(ventana)
    C.SetForegroundWindow(ventana)
    if unido then C.AttachThreadInput(propio, ajeno, 0) end
    return C.GetForegroundWindow() == ventana
  end)
  return ok and resultado
end

--- Enfoca en Herdr el espacio de trabajo y la pestaña de este Neovim (sin esperar).
function M.herdr()
  local ws, tab = vim.env.HERDR_WORKSPACE_ID, vim.env.HERDR_TAB_ID
  if vim.env.HERDR_ENV ~= "1" or not ws or not tab then return end
  local herdr = vim.env.HERDR_BIN_PATH or "herdr"
  pcall(vim.system, { herdr, "workspace", "focus", ws }, { text = true }, function()
    pcall(vim.system, { herdr, "tab", "focus", tab }, { text = true })
  end)
end

function M.todo()
  M.herdr()
  return M.ventana()
end

return M
