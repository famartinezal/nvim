local M = {}

local traducciones = {
  -- Selectores principales de LazyVim y Snacks (los nombres originales vienen en inglés).
  ["Buffers"] = "Archivos abiertos",
  ["Buffers (all)"] = "Todos los búferes",
  ["Commands"] = "Buscar comandos",
  ["Find Files"] = "Buscar archivos",
  ["Find Files (cwd)"] = "Buscar archivos en la carpeta actual",
  ["Find Files (Root Dir)"] = "Buscar archivos del proyecto",
  ["Recent"] = "Archivos recientes",
  ["Recent (cwd)"] = "Recientes de la carpeta actual",
  ["Smart Open"] = "Abrir archivos recientes y del proyecto",
  ["Projects"] = "Abrir proyectos",
  ["New File"] = "Crear archivo nuevo",
  ["Terminal (Root Dir)"] = "Terminal del proyecto",
  ["Terminal (cwd)"] = "Terminal de la carpeta actual",
  ["Zoxide Dirs"] = "Carpetas frecuentes",
  ["Live Grep"] = "Buscar texto en archivos",
  ["Neovim Help"] = "Ayuda de Neovim",
  ["Help"] = "Ayuda de Neovim",
  ["Files"] = "Archivos",
  -- Búsqueda, navegación y herramientas de código.
  ["Autocmds"] = "Autocomandos de Neovim",
  ["Buffer Lines"] = "Buscar líneas del búfer actual",
  ["Grep Open Buffers"] = "Buscar texto en búferes abiertos",
  ["Command History"] = "Historial de comandos",
  ["Diagnostics"] = "Diagnósticos del proyecto",
  ["Buffer Diagnostics"] = "Diagnósticos del búfer actual",
  ["Focus Symbols Window"] = "Enfocar ventana de símbolos",
  ["Grep (cwd)"] = "Buscar texto en la carpeta actual",
  ["Help Pages"] = "Ayuda de Neovim",
  ["Highlights"] = "Resaltados de sintaxis",
  ["Icons"] = "Buscar iconos",
  ["Jumps"] = "Historial de saltos",
  ["Keymaps"] = "Atajos de teclado",
  ["Location List"] = "Lista de ubicaciones",
  ["Man Pages"] = "Páginas del manual del sistema",
  ["Next Symbol"] = "Siguiente símbolo",
  ["Toggle Symbols Navigation (Float)"] = "Mostrar u ocultar navegación de símbolos (flotante)",
  ["Search for Plugin Spec"] = "Buscar configuración de complementos",
  ["Previous Symbol"] = "Símbolo anterior",
  ["Quickfix List"] = "Lista de correcciones rápidas",
  ["Resume"] = "Reanudar el último selector",
  ["Search and Replace"] = "Buscar y reemplazar",
  ["Visual selection or word (Root Dir)"] = "Buscar selección o palabra en el proyecto",
  ["Visual selection or word (cwd)"] = "Buscar selección o palabra en la carpeta actual",
  ["Undotree"] = "Árbol de deshacer",
  ["Toggle Symbols Outline"] = "Mostrar u ocultar esquema de símbolos",
  ["Registers"] = "Registros de Vim",
  ["TODOs (All)"] = "TODOs de todo el proyecto",
  ["TODOs by Keyword"] = "Buscar TODOs por palabra clave",
  ["Notification History"] = "Historial de notificaciones",
  ["Scratch Buffer"] = "Búfer temporal",
  ["Select Scratch Buffer"] = "Elegir búfer temporal",
  ["Switch to Other Buffer"] = "Cambiar al búfer anterior",
  ["Delete Buffer"] = "Cerrar búfer actual",
  ["Delete Buffer and Window"] = "Cerrar búfer y ventana",
  ["Delete Other Buffers"] = "Cerrar los demás búferes",
  ["Delete Invisible Buffers"] = "Cerrar búferes sin ventana",
  ["Delete Buffers to the Right"] = "Cerrar búferes a la derecha",
  ["Delete Buffers to the Left"] = "Cerrar búferes a la izquierda",
  -- Menú de código.
  ["Line Diagnostics"] = "Diagnósticos de la línea",
  ["Format"] = "Formatear código",
  ["Format Injected Langs"] = "Formatear lenguajes incrustados",
  ["Mason"] = "Gestor de herramientas (Mason)",
  ["Rename File"] = "Cambiar nombre del archivo",
  ["Symbols (Trouble)"] = "Símbolos (Trouble)",
  ["LSP references/definitions/... (Trouble)"] = "Referencias y definiciones LSP (Trouble)",
  ["Insert R chunk"] = "Insertar bloque de R",
  ["Insert Python chunk"] = "Insertar bloque de Python",
  ["Insert Lua chunk"] = "Insertar bloque de Lua",
  ["Insert Julia chunk"] = "Insertar bloque de Julia",
  ["Insert Bash chunk"] = "Insertar bloque de Bash",
  ["Insert Observable JS chunk"] = "Insertar bloque de Observable JS",
  ["Insert D3 import"] = "Insertar importación de D3",
  ["Insert Observable viewof Pattern"] = "Insertar patrón viewof de Observable",
  ["Rust Code Action"] = "Acción de código de Rust",
  -- Acciones de Copilot Chat.
  ["CopilotChat: Toggle"] = "Chat de Copilot: Mostrar u ocultar",
  ["CopilotChat: Open"] = "Chat de Copilot: Abrir chat",
  ["CopilotChat: Close"] = "Chat de Copilot: Cerrar chat",
  ["Copilot: Generate code at cursor"] = "Copilot: Generar código aquí",
  ["CopilotChat: Quick question"] = "Chat de Copilot: Hacer una pregunta",
  ["CopilotChat: Select prompt"] = "Chat de Copilot: Elegir instrucción",
  ["CopilotChat: Select model"] = "Chat de Copilot: Elegir modelo",
  ["CopilotChat: Reset chat"] = "Chat de Copilot: Reiniciar conversación",
  ["CopilotChat: Stop generation"] = "Chat de Copilot: Detener generación",
  ["CopilotChat: Save session"] = "Chat de Copilot: Guardar conversación",
  ["CopilotChat: Load session"] = "Chat de Copilot: Abrir conversación guardada",
  ["CopilotChat: Explain"] = "Chat de Copilot: Explicar código",
  ["CopilotChat: Review"] = "Chat de Copilot: Revisar código",
  ["CopilotChat: Fix code"] = "Chat de Copilot: Corregir código",
  ["CopilotChat: Fix error"] = "Chat de Copilot: Corregir error",
  ["CopilotChat: Generate tests"] = "Chat de Copilot: Generar pruebas",
  ["CopilotChat: Refactor"] = "Chat de Copilot: Refactorizar código",
  ["CopilotChat: Better names"] = "Chat de Copilot: Mejorar nombres",
  ["CopilotChat: Documentation"] = "Chat de Copilot: Generar documentación",
  ["CopilotChat: JSDocs"] = "Chat de Copilot: Generar documentación JSDoc",
  ["CopilotChat: GitHub docs"] = "Chat de Copilot: Documentar para GitHub",
  ["CopilotChat: Social media post"] = "Chat de Copilot: Redactar publicación para redes",
  ["CopilotChat: Swagger API docs"] = "Chat de Copilot: Documentar API con Swagger",
  ["CopilotChat: Swagger JSDocs"] = "Chat de Copilot: Generar JSDoc con Swagger",
  ["CopilotChat: Optimize (built-in)"] = "Chat de Copilot: Optimizar código",
  ["CopilotChat: Generate commit msg"] = "Chat de Copilot: Crear mensaje de commit",
  ["CopilotChat: Summarize"] = "Chat de Copilot: Resumir texto",
  ["CopilotChat: Spelling"] = "Chat de Copilot: Revisar ortografía",
  ["CopilotChat: Wording"] = "Chat de Copilot: Mejorar redacción",
  ["CopilotChat: Concise"] = "Chat de Copilot: Hacer más conciso",
  ["Open Oil (floating)"] = "Abrir explorador de archivos",
  ["Keywordprg"] = "Consultar ayuda de la palabra",
  ["Lazy"] = "Gestor de plugins (Lazy)",
  ["LazyVim Changelog"] = "Cambios de LazyVim",
  ["Neovim News"] = "Novedades de Neovim",
  ["Split Window Below"] = "Dividir ventana hacia abajo",
  ["Toggle Scratch Buffer"] = "Mostrar u ocultar búfer temporal",
  ["Grep (Root Dir)"] = "Buscar texto en el proyecto",
  ["Split Window Right"] = "Dividir ventana a la derecha",
  ["Find Files (Root Dir)"] = "Buscar archivos del proyecto",
  ["debug"] = "Depuración",
}

local function traducir(desc)
  local cantidad = desc:match("^(%d+) keymaps?$")
  if cantidad then
    return cantidad .. (cantidad == "1" and " atajo" or " atajos")
  end
  return traducciones[desc] or desc
end

function M.setup()
  local wk = require("which-key")
  if not wk.did_setup then
    wk.setup()
  end
  wk.add({ { "<leader>c", group = "Código · F5 línea/sel. · F6 bloque/sel. · Ctrl+Enter instrucción · Mayús+Enter bloque y avanza", mode = { "n", "x" } }, { "<leader>i", group = "Insertar en el documento", mode = { "n", "x" } }, { "<leader>cx", group = "Otras acciones de consola", mode = { "n", "x" } } })

  local function registrar()
    local opciones = require("which-key.config").options
    opciones.icons.keys.C = "Control+"
    local reemplazos = opciones.replace.desc
    if not vim.tbl_contains(reemplazos, traducir) then
      table.insert(reemplazos, traducir)
    end
    if opciones.filter ~= M.filtro then
      local filtro_anterior = opciones.filter
      local ocultos = {}
      for _, tecla in ipairs({ "K", "L", "N" }) do
        ocultos[vim.keycode("<leader>" .. tecla)] = true
      end
      local prefijo_oculto = vim.keycode("<leader>r")
      M.filtro = function(mapa)
        if mapa.lhs then
          local lhs = vim.keycode(mapa.lhs)
          if ocultos[lhs] or lhs:sub(1, #prefijo_oculto) == prefijo_oculto then
            return false
          end
        end
        return filtro_anterior(mapa)
      end
      opciones.filter = M.filtro
    end
  end
  if vim.v.vim_did_enter == 1 then
    vim.schedule(registrar)
  else
    vim.api.nvim_create_autocmd("VimEnter", {
      once = true,
      callback = function()
        vim.schedule(registrar)
      end,
    })
  end

  -- El pie no tiene opción de traducción; limitar el cambio a sus tres etiquetas.
  local text = require("which-key.text")
  if not text._pie_en_espanol then
    local append = text.append
    local pie = { [" close"] = " cerrar", [" back"] = " volver", [" scroll"] = " desplazar" }
    text.append = function(self, contenido, estilo)
      if estilo == "WhichKeySeparator" and type(contenido) == "string" then
        contenido = pie[contenido] or contenido
      end
      return append(self, contenido, estilo)
    end
    text._pie_en_espanol = true
  end
end

return M
