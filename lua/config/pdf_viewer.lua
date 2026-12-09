-- Usa SumatraPDF para abrir resultados PDF sin cambiar el visor de HTML/web.
local M = {}

-- false = ya se buscó y no está; nil = aún no se ha buscado.
local encontrado

-- Primero la ruta de instalación habitual, que se comprueba al instante. Buscar en el
-- PATH cuesta unos 30 ms por intento en este equipo, así que solo se hace si no está
-- ahí, y el resultado se guarda para el resto de la sesión.
function M.executable()
  if encontrado ~= nil then
    return encontrado or nil
  end
  local fija = vim.env.LOCALAPPDATA and vim.fs.joinpath(vim.env.LOCALAPPDATA, "SumatraPDF", "SumatraPDF.exe")
  if fija and vim.uv.fs_stat(fija) then
    encontrado = fija
  else
    local en_path = vim.fn.exepath("SumatraPDF")
    encontrado = en_path ~= "" and en_path or false
  end
  return encontrado or nil
end

function M.open(ruta)
  if ruta:lower():match("%.pdf$") then
    local exe = M.executable()
    if exe then
      local ok, proceso = pcall(vim.fn.jobstart, { exe, "-reuse-instance", ruta }, { detach = true })
      if ok and proceso > 0 then
        return true
      end
      return false, ok and "SumatraPDF no pudo iniciarse" or proceso
    end
  end

  local _, err = vim.ui.open(ruta)
  return err == nil, err
end

return M
