-- Copilot con las sugerencias en línea propias de Neovim 0.12 (extra ai.copilot-native).
-- Ctrl+y acepta, Alt+] y Alt+[ cambian de sugerencia. Entrar: :LspCopilotSignIn
local sin_copilot = { "copilot-chat", "gitcommit", "help", "man", "qf", "oil", "bigfile" }

-- Neovim 0.12 fija en 200 ms la pausa antes de pedir una sugerencia en línea.
-- El API público aún no expone ese valor: bajamos la pausa solo para Typst y
-- cancelamos peticiones viejas para que una respuesta anterior no llegue tarde.
local function acelerar_typst()
  require("vim.lsp.inline_completion") -- registra la capacidad interna en Neovim 0.12
  local capacidades = vim.lsp._capability and vim.lsp._capability.all
  local completor = capacidades and capacidades.inline_completion
  if not completor or type(completor.automatic_request) ~= "function" or completor.typst_rapido then
    return
  end

  local automatic_request = completor.automatic_request
  completor.automatic_request = function(self)
    if vim.bo[self.bufnr].filetype ~= "typst" then
      return automatic_request(self)
    end

    self:show()
    self:reset_timer()
    self.timer = vim.defer_fn(function()
      if not vim.api.nvim_buf_is_valid(self.bufnr) then
        return
      end
      if vim.lsp.util._cancel_requests then
        vim.lsp.util._cancel_requests({
          bufnr = self.bufnr,
          method = "textDocument/inlineCompletion",
          type = "pending",
        })
      end
      self:request(vim.lsp.protocol.InlineCompletionTriggerKind.Automatic)
    end, 80)
  end
  completor.typst_rapido = true
end

acelerar_typst()

local grupo = vim.api.nvim_create_augroup("CopilotInlineCompletion", { clear = true })
vim.api.nvim_create_autocmd("LspAttach", {
  group = grupo,
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if client and client.name == "copilot" and client:supports_method("textDocument/inlineCompletion", ev.buf) then
      vim.lsp.inline_completion.enable(true, { bufnr = ev.buf })
    end
  end,
})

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
  local tamano
  if archivo:lower():match("%.ipynb$") then
    -- El JSON puede ser grande por sus salidas, que no forman parte del texto editable.
    tamano = vim.api.nvim_buf_get_offset(buf, vim.api.nvim_buf_line_count(buf))
  else
    local datos = vim.uv.fs_stat(archivo)
    tamano = datos and datos.size
  end
  return not (tamano and tamano > 100 * 1024)
end

return {
  "neovim/nvim-lspconfig",
  opts = {
    servers = {
      copilot = {
        -- Los cuadernos y documentos Quarto se editan como Markdown. Copilot no
        -- reconoce el languageId "quarto" y lo registra como lenguaje desconocido.
        get_language_id = function(_, filetype)
          return (filetype == "quarto" or filetype == "qmd") and "markdown" or filetype
        end,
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
