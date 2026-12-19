-- «Resumir y explicar en sencillo» con las dos IA, sobre texto seleccionado:
--   <leader>az  CodeCompanion · <leader>kz  Copilot (la misma letra en las dos)
-- En el archivo se usa la instrucción /resumir (CodeCompanion) o /Resumir (Copilot).
-- Dentro de un chat, lo seleccionado (p. ej. parte de una respuesta larga) se manda a ese
-- mismo chat con la misma instrucción. El texto de la instrucción está en prompts/comun.lua.

local M = {}

--- Instrucción común, leída de prompts/comun.lua (la misma de /resumir).
function M.instruccion()
  return require("config.ia").comun().resumir
    or "Resume y explica este contenido de forma breve y en lenguaje sencillo."
end

--- Líneas de la selección visual actual (se llama con la selección aún activa).
function M.seleccion()
  return vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
end

local function mensaje(lineas)
  return M.instruccion() .. "\n\nFragmento:\n\n`````text\n" .. table.concat(lineas, "\n") .. "\n`````"
end

local function avisar(msg, nivel)
  vim.notify(msg, nivel or vim.log.levels.INFO, { title = "IA" })
end

--- Selección dentro del chat de CodeCompanion: se pide el resumen en ese mismo chat.
function M.en_chat_codecompanion(buf, lineas)
  local ok, chat = pcall(function() return require("codecompanion").buf_get_chat(buf) end)
  if not (ok and chat) then
    return avisar("No encontré el chat de CodeCompanion de esta ventana.", vim.log.levels.WARN)
  end
  if chat.current_request then
    return avisar("La IA aún está respondiendo: espera a que termine o detenla con Ctrl+c.", vim.log.levels.WARN)
  end
  chat.prompt:add({ content = mensaje(lineas) })
  chat:submit()
end

--- Selección dentro del chat de Copilot: se pide el resumen en ese mismo chat, sin
--- adjuntar la selección del archivo (resources vacío).
function M.en_chat_copilot(lineas)
  -- En Copilot, una línea que empieza con «> » se guarda como instrucción fija (sticky)
  local limpias = vim.tbl_map(function(l) return (l:gsub("^> ", " > ")) end, lineas)
  require("CopilotChat").ask(mensaje(limpias), { resources = {} })
end

return M
