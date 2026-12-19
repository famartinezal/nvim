-- Menú de acciones de CodeCompanion (<leader>ap) en español.
--
-- La paleta junta: acciones fijas (action_palette/static.lua), plantillas de fábrica
-- (prompt_library/builtins/*.md) y tus instrucciones (prompts/*.md). Las dos primeras
-- vienen en inglés: aquí se traducen su nombre, descripción y título de submenú.
-- Solo cambia el texto: los atajos (/commit, /explain…) dependen de opts.alias, no del nombre.
-- Si una versión nueva del plugin cambia un nombre, esa entrada sale en inglés, sin fallar.

local M = {}

-- Nombre en inglés → texto en español. «menu» es el título del submenú, si lo tiene.
-- «(de fábrica)» distingue las que repiten una instrucción tuya de prompts/.
local traducciones = {
  -- Acciones fijas
  ["Chat"] = {
    name = "💬 Chat nuevo",
    description = "Abre un chat nuevo; con una selección, la lleva como contexto",
  },
  ["Open chats ..."] = {
    name = "💬 Chats abiertos …",
    description = "Volver a uno de los chats abiertos",
    menu = "Elige un chat",
  },
  ["Saved sessions ..."] = {
    name = "💾 Chats guardados …",
    description = "Retomar un chat que guardaste con /save",
    menu = "Elige un chat guardado",
  },
  ["Chat with rules ..."] = {
    name = "📜 Chat con reglas …",
    description = "Abre un chat con unas reglas: tu perfil o el CLAUDE.md del proyecto",
    menu = "Elige las reglas",
  },
  -- Plantillas de fábrica (sus instrucciones a la IA siguen en inglés; la respuesta sale en español)
  ["Code workflow"] = {
    name = "🔁 Escribir código en dos pasos",
    description = "La IA escribe el código y luego lo revisa: corrección, estilo y eficiencia",
  },
  ["Commit message"] = {
    name = "Mensaje de commit (de fábrica, /commit)",
    description = "Mensaje en Conventional Commits a partir del diff. Tu versión en español es /mensaje",
  },
  ["Help with CodeCompanion"] = {
    name = "❓ Preguntar sobre CodeCompanion",
    description = "Responde dudas del complemento leyendo solo su documentación",
  },
  ["Inline prompt"] = {
    name = "🧩 Editar con una instrucción",
    description = "Escribes qué cambiar y la IA lo propone en el archivo (cambios revisables)",
  },
  ["Explain code"] = {
    name = "Explicar código (de fábrica, /explain)",
    description = "Explica paso a paso el código seleccionado",
  },
  ["Fix code"] = {
    name = "Corregir código (de fábrica)",
    description = "Busca errores en la selección y propone el código corregido",
  },
  ["Explain LSP diagnostics"] = {
    name = "Explicar diagnósticos del LSP (de fábrica)",
    description = "Explica los errores y advertencias del LSP de la selección",
  },
}

-- Plantillas de fábrica que no se muestran. «Upgrade Tools» solo migra herramientas
-- propias de la v18 a la v19 de CodeCompanion; aquí no hay herramientas propias.
local ocultas = { ["Upgrade Tools"] = true }

local function traducir(item)
  local t = traducciones[item.name]
  if not t then
    return item
  end
  item.name, item.description = t.name, t.description
  if t.menu and item.picker then
    item.picker.prompt = t.menu
  end
  return item
end

-- Traduce las acciones fijas, una sola vez (el módulo del plugin se carga una vez).
local function traducir_fijas(fijas)
  for _, item in ipairs(fijas) do
    traducir(item)
  end
end

-- Las plantillas de fábrica se leen del disco al abrir la paleta por primera vez:
-- se envuelve la función que las carga para traducirlas al vuelo.
local function traducir_plantillas()
  local ok, biblioteca = pcall(require, "codecompanion.prompt_library")
  if not ok or type(biblioteca.load_builtins) ~= "function" or biblioteca._ia_original then
    return
  end
  biblioteca._ia_original = biblioteca.load_builtins
  biblioteca.load_builtins = function(...)
    local salida = {}
    for _, item in ipairs(biblioteca._ia_original(...) or {}) do
      if not ocultas[item.name] then
        salida[#salida + 1] = traducir(item)
      end
    end
    return salida
  end
end

-- Traduce la paleta y pone `primeras` al inicio, en ese orden (la paleta muestra las
-- entradas en orden de llegada, sin ordenarlas). Se llama después de setup().
function M.preparar(primeras)
  local ok, fijas = pcall(require, "codecompanion.action_palette.static")
  if ok and type(fijas) == "table" then
    traducir_fijas(fijas)
    for i = #primeras, 1, -1 do
      table.insert(fijas, 1, primeras[i])
    end
  end
  traducir_plantillas()
end

return M
