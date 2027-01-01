-- Publica la dirección RPC de la instancia activa para la búsqueda inversa de Sumatra.
local M = {}
local archivo = vim.fn.stdpath("state") .. "/sumatra-nvim-server.txt"

local function publicar()
  local servidor = vim.v.servername
  if not servidor or servidor == "" or #vim.api.nvim_list_uis() == 0 then
    return
  end

  local ok = pcall(function()
    vim.fn.writefile({ servidor }, archivo)
  end)
  if not ok then
    vim.notify("No se pudo registrar el servidor Neovim para Sumatra", vim.log.levels.WARN)
  end
end

function M.setup()
  local grupo = vim.api.nvim_create_augroup("sumatra_busqueda_inversa", { clear = true })
  vim.api.nvim_create_autocmd({ "VimEnter", "BufEnter", "FocusGained" }, {
    group = grupo,
    callback = publicar,
  })
  publicar()
end

return M
