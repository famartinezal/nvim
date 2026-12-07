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
  ["Buffer Diagnostics (Trouble)"] = "Diagnósticos del búfer actual (Trouble)",
  ["Focus Symbols Window"] = "Enfocar ventana de símbolos",
  ["Grep (cwd)"] = "Buscar texto en la carpeta actual",
  ["Help Pages"] = "Ayuda de Neovim",
  ["Highlights"] = "Resaltados de sintaxis",
  ["Icons"] = "Buscar iconos",
  ["Jumps"] = "Historial de saltos",
  ["Keymaps"] = "Atajos de teclado",
  ["Location List"] = "Lista de ubicaciones",
  ["Location List (Trouble)"] = "Lista de ubicaciones (Trouble)",
  ["Man Pages"] = "Páginas del manual del sistema",
  ["Next Symbol"] = "Siguiente símbolo",
  ["Toggle Symbols Navigation (Float)"] = "Mostrar u ocultar navegación de símbolos (flotante)",
  ["Search for Plugin Spec"] = "Buscar configuración de complementos",
  ["Previous Symbol"] = "Símbolo anterior",
  ["Quickfix List"] = "Lista de correcciones rápidas",
  ["Quickfix List (Trouble)"] = "Lista de correcciones rápidas (Trouble)",
  ["Resume"] = "Reanudar el último selector",
  ["Search and Replace"] = "Buscar y reemplazar",
  ["Search & Replace"] = "Buscar y reemplazar",
  ["Visual selection or word (Root Dir)"] = "Buscar selección o palabra en el proyecto",
  ["Visual selection or word (cwd)"] = "Buscar selección o palabra en la carpeta actual",
  ["Undotree"] = "Árbol de deshacer",
  ["Toggle Symbols Outline"] = "Mostrar u ocultar esquema de símbolos",
  ["Registers"] = "Registros de Vim",
  ["TODOs (All)"] = "Pendientes de todo el proyecto",
  ["📝 TODOs (All)"] = "📝 Pendientes de todo el proyecto",
  ["TODOs by Keyword"] = "Buscar pendientes por palabra clave",
  ["📝 TODOs by Keyword"] = "📝 Buscar pendientes por palabra clave",
  ["Clear All Notifications"] = "Borrar todas las notificaciones",
  ["Show Only Errors"] = "Mostrar solo errores",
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
  ["Todo (Trouble)"] = "Pendientes (Trouble)",
  ["Diagnostics (Trouble)"] = "Diagnósticos del proyecto (Trouble)",
  ["Todo/Fix/Fixme (Trouble)"] = "Pendientes y correcciones (Trouble)",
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
  ["Git Blame Line"] = "Ver autoría de la línea",
  ["Git Browse"] = "Abrir en GitHub",
  ["Git Diff (hunks)"] = "Diferencias de Git (fragmentos)",
  ["Git Diff (origin)"] = "Diferencias con origin",
  ["Lazygit Current File History"] = "Historial del archivo actual (Lazygit)",
  ["Lazygit (Root Dir)"] = "Lazygit (raíz del proyecto)",
  ["Lazygit (cwd)"] = "Lazygit (carpeta actual)",
  ["GitHub Issues (open)"] = "Incidencias abiertas de GitHub",
  ["GitHub Issues (all)"] = "Todas las incidencias de GitHub",
  ["Lazygit Log (cwd)"] = "Historial de Git (carpeta actual)",
  ["Git Log (cwd)"] = "Historial de Git (carpeta actual)",
  ["GitHub Pull Requests (open)"] = "Solicitudes de integración abiertas de GitHub",
  ["GitHub Pull Requests (all)"] = "Todas las solicitudes de integración de GitHub",
  ["Git Status"] = "Estado de Git",
  ["Git Stash"] = "Cambios guardados de Git",
  ["Git Browse (copy)"] = "Copiar enlace de GitHub",
  ["Disable Animations"] = "Desactivar animaciones",
  ["Enable Animations"] = "Activar animaciones",
  ["Enable Tabline"] = "Mostrar la barra de pestañas",
  ["Disable Tabline"] = "Ocultar la barra de pestañas",
  ["Disable Dark Background"] = "Desactivar el fondo oscuro",
  ["Enable Dark Background"] = "Activar el fondo oscuro",
  ["Disable Conceal Level"] = "Desactivar el ocultamiento de sintaxis",
  ["Enable Conceal Level"] = "Activar el ocultamiento de sintaxis",
  ["Colorschemes"] = "Esquemas de colores",
  ["Disable Diagnostics"] = "Desactivar diagnósticos",
  ["Enable Diagnostics"] = "Activar diagnósticos",
  ["Enable Dimming"] = "Activar la atenuación",
  ["Disable Dimming"] = "Desactivar la atenuación",
  ["Disable Auto Format (Global)"] = "Desactivar el formato automático (global)",
  ["Enable Auto Format (Global)"] = "Activar el formato automático (global)",
  ["Disable Auto Format (Buffer)"] = "Desactivar el formato automático (búfer)",
  ["Enable Auto Format (Buffer)"] = "Activar el formato automático (búfer)",
  ["Enable Indent Guides"] = "Mostrar guías de indentación",
  ["Disable Indent Guides"] = "Ocultar guías de indentación",
  ["Enable Inlay Hints"] = "Mostrar sugerencias insertadas",
  ["Disable Inlay Hints"] = "Ocultar sugerencias insertadas",
  ["Inspect Pos"] = "Inspeccionar posición",
  ["Inspect Tree"] = "Inspeccionar árbol de sintaxis",
  ["Enable Relative Number"] = "Activar numeración relativa",
  ["Disable Relative Number"] = "Desactivar numeración relativa",
  ["Dismiss All Notifications"] = "Descartar todas las notificaciones",
  ["Disable Mini Pairs"] = "Desactivar pares automáticos (Mini Pairs)",
  ["Enable Mini Pairs"] = "Activar pares automáticos (Mini Pairs)",
  ["Redraw / Clear hlsearch / Diff Update"] = "Redibujar / limpiar resaltado de búsqueda / actualizar diferencias",
  ["Enable Spelling"] = "Activar el corrector ortográfico",
  ["Disable Spelling"] = "Desactivar el corrector ortográfico",
  ["Disable Smooth Scroll"] = "Desactivar el desplazamiento suave",
  ["Enable Smooth Scroll"] = "Activar el desplazamiento suave",
  ["Toggle Twilight"] = "Activar o desactivar Twilight",
  ["Enable Treesitter Highlight"] = "Activar el resaltado de Tree-sitter",
  ["Disable Treesitter Highlight"] = "Desactivar el resaltado de Tree-sitter",
  ["Enable Wrap"] = "Activar el ajuste de línea",
  ["Disable Wrap"] = "Desactivar el ajuste de línea",
  ["Enable Zen Mode"] = "Activar el modo Zen",
  ["Disable Zen Mode"] = "Desactivar el modo Zen",
  ["Delete Window"] = "Cerrar ventana",
  ["Enable Zoom Mode"] = "Activar el modo de zoom",
  ["Disable Zoom Mode"] = "Desactivar el modo de zoom",
  ["Toggle Dim"] = "Activar o desactivar la atenuación",
  ["🔅 Toggle Dim"] = "Activar o desactivar la atenuación",
  ["Disable Highlight Search"] = "Desactivar el resaltado de búsqueda",
  ["Enable Highlight Search"] = "Activar el resaltado de búsqueda",
  ["Enable Line Numbers"] = "Activar los números de línea",
  ["Disable Line Numbers"] = "Desactivar los números de línea",
  ["Enable Relative Numbers"] = "Activar los números relativos",
  ["Disable Relative Numbers"] = "Desactivar los números relativos",
  ["Enable Spell Check"] = "Activar el corrector ortográfico",
  ["Disable Spell Check"] = "Desactivar el corrector ortográfico",
  ["Enable Word Wrap"] = "Activar el ajuste de línea",
  ["Disable Word Wrap"] = "Desactivar el ajuste de línea",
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
  ["Run with Args"] = "Ejecutar con argumentos",
  ["Toggle Breakpoint"] = "Activar o desactivar punto de interrupción",
  ["Breakpoint Condition"] = "Condición del punto de interrupción",
  ["Continue"] = "Continuar",
  ["Run to Cursor"] = "Ejecutar hasta el cursor",
  ["Go to Line (No Execute)"] = "Ir a la línea (sin ejecutar)",
  ["Step Into"] = "Entrar en la función",
  ["Down"] = "Bajar en la pila",
  ["Up"] = "Subir en la pila",
  ["Run Last"] = "Repetir la última ejecución",
  ["Step Out"] = "Salir de la función",
  ["Step Over"] = "Avanzar sin entrar en la función",
  ["Pause"] = "Pausar",
  ["+Pause"] = "+Pausar",
  ["Toggle REPL"] = "Mostrar u ocultar la consola interactiva",
  ["Session"] = "Sesión de depuración",
  ["Terminate"] = "Finalizar depuración",
  ["Widgets"] = "Paneles de depuración",
  ["Debug Class"] = "Depurar clase",
  ["Debug Method"] = "Depurar método",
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
  wk.add({ { "<leader>q", group = "Documentos y Quickfix · F7 vista previa · F8 compilar documento o ejecutar cuaderno", mode = { "n", "x" } }, { "<leader>c", group = "Código · F5 línea/sel. · F6 bloque/sel. · Ctrl+Enter instrucción · Mayús+Enter bloque y avanza", mode = { "n", "x" } }, { "<leader>i", group = "Insertar en el documento", mode = { "n", "x" } }, { "<leader>cx", group = "Otras acciones de consola", mode = { "n", "x" } } })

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
