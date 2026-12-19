-- /ayuda en el chat de CodeCompanion: que se note y que funcione como /Ayuda en Copilot.
--
-- Al elegir /ayuda en el menú (Enter), CodeCompanion borra el texto y agrega la guía como
-- mensaje oculto: no se veía nada y parecía que no había funcionado. Ahora queda escrito
-- «❓ Mi duda:» con el cursor al final y un aviso de qué hacer.
-- Si escribes «/ayuda tu pregunta» completo sin elegirlo del menú, CodeCompanion lo enviaba
-- tal cual, sin la guía. Ahora, al enviar, se agrega la guía y la línea pasa a «❓ Mi duda: …».

local M = {}

local MARCA = "GUÍA:" -- está en el texto de prompts/comun.lua (ayuda)

local function tiene_guia(chat)
  for _, m in ipairs(chat.messages or {}) do
    if m.role == "system" and type(m.content) == "string" and m.content:find(MARCA, 1, true) then
      return true
    end
  end
  return false
end

local function cargar_guia(chat)
  if not tiene_guia(chat) then
    chat:add_message({ role = "system", content = require("config.ia").comun().ayuda() }, { visible = false })
  end
end

--- Deja el cursor al final del chat, en modo insertar, listo para escribir la duda.
function M.listo_para_preguntar(chat)
  vim.schedule(function()
    local win = chat and chat.ui and chat.ui.winnr
    if not (win and vim.api.nvim_win_is_valid(win)) then
      return
    end
    vim.api.nvim_set_current_win(win)
    local n = vim.api.nvim_buf_line_count(chat.bufnr)
    local ultima = vim.api.nvim_buf_get_lines(chat.bufnr, n - 1, n, false)[1] or ""
    if ultima:match(":$") then -- «❓ Mi duda:»: un espacio para no escribir pegado
      ultima = ultima .. " "
      vim.api.nvim_buf_set_lines(chat.bufnr, n - 1, n, false, { ultima })
    end
    vim.api.nvim_win_set_cursor(win, { n, #ultima })
    vim.cmd("startinsert!")
    vim.notify("❓ Guía de la IA cargada: escribe tu duda y Ctrl+Enter.", vim.log.levels.INFO, { title = "IA" })
  end)
end

-- Al enviar: si tu mensaje tiene una línea «/ayuda …», se carga la guía y se reescribe la línea
local function ayuda_escrita(chat)
  local lineas = vim.api.nvim_buf_get_lines(chat.bufnr, 0, -1, false)
  local desde = 1
  for i = #lineas, 1, -1 do
    if lineas[i]:match("^##%s") then -- encabezado de tu mensaje (## Yo)
      desde = i + 1
      break
    end
  end
  for i = desde, #lineas do
    local resto = lineas[i]:match("^%s*/ayuda(.*)$")
    if resto and (resto == "" or resto:match("^%s")) then -- /ayuda sola o seguida de espacio, no «/ayudante»
      vim.api.nvim_buf_set_lines(chat.bufnr, i - 1, i, false, { vim.trim("❓ Mi duda: " .. vim.trim(resto)) })
      cargar_guia(chat)
      return
    end
  end
end

function M.setup()
  if M._listo then
    return
  end
  M._listo = true

  local comandos = require("codecompanion.interactions.chat.slash_commands")
  local ejecutar = comandos.run
  comandos.run = function(selected, chat)
    local r = ejecutar(selected, chat)
    local opts = selected and selected.config and selected.config.opts
    if chat and opts and opts.alias == "ayuda" then
      M.listo_para_preguntar(chat)
    end
    return r
  end

  local Chat = require("codecompanion.interactions.chat")
  local enviar = Chat.submit
  Chat.submit = function(self, opts)
    pcall(ayuda_escrita, self)
    return enviar(self, opts)
  end
end

return M
