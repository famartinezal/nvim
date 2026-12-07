-- Usa SumatraPDF para abrir resultados PDF sin cambiar el visor de HTML/web.
local M = {}

function M.executable()
  local candidatos = {
    vim.fn.exepath("SumatraPDF.exe"),
    vim.fn.exepath("SumatraPDF"),
    vim.env.LOCALAPPDATA
        and vim.fs.joinpath(vim.env.LOCALAPPDATA, "SumatraPDF", "SumatraPDF.exe")
        or nil,
  }

  for _, ruta in ipairs(candidatos) do
    if ruta and ruta ~= "" and vim.fn.executable(ruta) == 1 then
      return ruta
    end
  end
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
