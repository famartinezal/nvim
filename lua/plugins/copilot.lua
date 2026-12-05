-- Copilot con las sugerencias en línea propias de Neovim 0.12 (extra ai.copilot-native).
-- Ctrl+y acepta, Alt+] y Alt+[ cambian de sugerencia. Entrar: :LspCopilotSignIn
local sin_copilot = { "copilot-chat", "gitcommit", "help", "man", "qf", "oil", "bigfile" }

-- ¿Puede Copilot leer este archivo? Copilot envía el texto a GitHub.
local function permitido(buf)
  local archivo = vim.api.nvim_buf_get_name(buf)
  local tipo = vim.bo[buf].filetype
  if vim.bo[buf].buftype ~= "" or vim.tbl_contains(sin_copilot, tipo) or tipo:find("^snacks_") then
    return false
  end
  -- Carpetas privadas de la bóveda
  if require("config.rutas").es_privado(archivo) then
    return false
  end
  -- Claves y carpetas internas
  local a = vim.fs.normalize(archivo):lower()
  if vim.fs.basename(a):find("^%.env") or a:find("/.git/", 1, true) or a:find("/node_modules/", 1, true) then
    return false
  end
  local datos = vim.uv.fs_stat(archivo)
  return not (datos and datos.size > 100 * 1024)
end

return {
  "neovim/nvim-lspconfig",
  opts = {
    servers = {
      copilot = {
        -- Sin carpeta raíz, el asistente no se conecta al archivo
        root_dir = function(buf, conectar)
          if permitido(buf) then
            conectar(vim.fs.root(buf, ".git") or vim.fn.getcwd())
          end
        end,
      },
    },
  },
}
