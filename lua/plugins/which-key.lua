-- This file contains the configuration for the which-key.nvim plugin in Neovim.

return {
  -- Plugin: which-key.nvim
  -- URL: https://github.com/folke/which-key.nvim
  -- Description: A Neovim plugin that displays a popup with possible keybindings of the command you started typing.
  -- Evento, timeoutlen (300 ms) y <leader>? ya los pone LazyVim.
  "folke/which-key.nvim",

  -- LazyVim usa el estilo "helix"; se conserva el clásico de siempre.
  -- no_overlap = false: con el cursor en la parte baja, which-key encogía el menú para no
  -- taparlo (en 29 filas quedaban 5 opciones visibles de 19). El menú es pasajero.
  opts = { preset = "classic", win = { no_overlap = false } },

  -- Este debe ser el único `config` de which-key en toda la configuración: lazy.nvim
  -- usa solo el último que encuentra, y si falta wk.setup(opts) se pierden los
  -- grupos y las opciones de LazyVim.
  config = function(_, opts)
    require("which-key").setup(opts)
    require("config.which_key_es").setup()
    local wk = require("which-key")
    -- Register optimized groups (clean descriptions, consistent icons)
    wk.add({
      -- Sobrescribe las descripciones inglesas de gestión de búferes de LazyVim.
      { "<leader>bb", desc = "Cambiar al búfer anterior" },
      { "<leader>bd", desc = "Cerrar búfer actual" },
      { "<leader>bD", desc = "Cerrar búfer y ventana" },
      { "<leader>bi", desc = "Cerrar búferes sin ventana" },
      { "<leader>bo", desc = "Cerrar los demás búferes" },
      -- Hover helpers
      { "<C-p>", desc = "Ayuda flotante: fuente anterior", mode = { "n" } },
      { "<C-n>", desc = "Ayuda flotante: fuente siguiente", mode = { "n" } },
      -- File/Find operations (Snacks)
      { "<leader>f", group = "🔍 Find/Files" },
      { "<leader>ff", desc = "Archivos" },
      { "<leader>fg", desc = "Live Grep" },
      { "<leader>fb", desc = "Buffers" },
      { "<leader>fr", desc = "Recent" },
      { "<leader>fc", desc = "Commands" },
      { "<leader>fh", desc = "Help" },
      { "<leader>fG", desc = "Geodata" },
      { "<leader>fd", desc = "Archivos de datos" },
      { "<leader>fD", desc = "Documents" },
      { "<leader>fC", desc = "Archivos de código" },
      { "<leader>fX", desc = "Configs" },
      { "<leader>st", desc = "📝 Buscar TODOs de todo el proyecto" },
      { "<leader>sT", desc = "📝 Buscar TODOs por palabra clave" },
      { "<leader>fo", desc = "Abrir archivos recientes y del proyecto" },
      { "<leader>fz", desc = "Zoxide Dirs" },
      
      -- Version control
      { "<leader>g", group = "🐙 Git" },
      
      -- Claude Code, que se ejecuta en un panel de Herdr (claudecode.nvim)
      -- Reparto: Copilot (<leader>k) va incluido en la suscripción → explicar, revisar, preguntar.
      -- CodeCompanion (<leader>a) cobra por tokens a la API → editar con cambios revisables y modo agente.
      -- Títulos cortos: se muestran en una sola línea y antes se cortaban en 89 columnas
      { "<leader>a", group = "🤖 IA · CodeCompanion y Claude Code (API, pago por uso)" },
      { "<leader>C", group = "☁️ Colab" },
      { "<leader>k", group = "🧑‍✈️ Copilot (incluido) · 💬 chat · 🧩 código · ✍️ texto", mode = { "n", "v" } },

      -- Development tools
      { "<leader>d", group = "🐛 Depuración" },
      { "<leader>py", group = "🐍 Python" },
      { "<leader>o", group = "📓 Obsidian" },
      { "<leader>q", group = "📄 Documentos y Quickfix · F7 vista previa · F8 compilar documento o ejecutar cuaderno" },
      { "<leader>qx", desc = "Formatear código" },

      { "<leader>qv", desc = "Vista previa interactiva (F7)" },
      { "<leader>qj", desc = "Registro / errores de compilación" },
      { "<leader>ic", desc = "Insertar cita" },
      -- Ejecutar código en una consola de Herdr (herdr.lua)
      { "<leader>c", group = "💻 Código · F5 línea/sel. · F6 bloque/sel. · Ctrl+Enter instrucción · Mayús+Enter bloque y avanza" },
      { "<leader>i", group = "✍️ Insertar en el documento" },
      
      { "<leader>cx", group = "▶️ Otras acciones de consola" },
      
      -- Snacks features
      { "<leader>S", desc = "🗒️ Búfer temporal" },
      { "<leader>z", group = "🧘 Focus" },
      { "<leader>zz", desc = "Modo Zen" },
      { "<leader>zZ", desc = "Zen Zoom" },
      { "<leader>t", group = "🔧 Toggle" },
      { "<leader>n", group = "🔔 Notifications" },
      { "<leader>w", group = "💾 Save Operations" },
      { "<leader>nh", desc = "History" },
      
      -- Yank/Paste operations
      { "<leader>p", desc = "📋 Pegar desde el historial (después)", mode = { "n", "x" } },
      { "<leader>P", desc = "📋 Pegar desde el historial (antes)", mode = { "n", "x" } },
      { "<leader>y", group = "📋 Historial de copiado" },
      { "<leader>yc", desc = "📋 Borrar el historial de copiado" },
      { "<leader>yh", desc = "📋 Ver cuántos elementos hay en el historial de copiado" },
      
      
      -- Research bookmarks and marks (enhanced descriptions with context awareness)
      { "<leader>m", group = "🔖 Research Marks & Bookmarks", mode = { "n", "v" } },
      { "<leader>mr", desc = "📍 Marca: crear marcador", mode = { "n", "v" } },
      { "<leader>mb", desc = "◀️  Marca: volver a la anterior", mode = { "n", "v" } },
      { "<leader>mj", desc = "⬇️  Marca: ir a la siguiente", mode = { "n", "v" } },
      { "<leader>mk", desc = "⬆️  Marca: ir a la anterior", mode = { "n", "v" } },
      { "<leader>ml", desc = "📋 Marca: ver marcadores", mode = { "n", "v" } },
      { "<leader>mf", desc = "📁 Marca: ver archivos con marcadores", mode = { "n", "v" } },
      { "<leader>mn", desc = "🎯 Marca: ir a la más cercana", mode = { "n", "v" } },
      { "<leader>mD", desc = "🗑️  Marca: borrar TODOS los marcadores", mode = { "n", "v" } },
      { "<leader>mp", desc = "📄 Marca: pegar en la última ubicación", mode = { "n", "v" } },
      { "<leader>mP", desc = "📚 Marca: pegar en todas las ubicaciones", mode = { "n", "v" } },
      { "<leader>ms", desc = "🎛️  Marca: modo de selección", mode = { "n", "v" } },
      { "<leader>md", desc = "🧹 Marca: borrar las marcas de Vim", mode = { "n", "v" } },
      
      -- Enhanced file management (profiler disabled due to conflicts)
      { "<leader>td", desc = "Activar o desactivar la atenuación" },

      -- Citations (per filetype)
      { "<leader>qb", desc = "📖 Abrir bibliografía" },
    })
  end,
}
