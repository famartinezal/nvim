-- This file contains the configuration for the which-key.nvim plugin in Neovim.

return {
  -- Plugin: which-key.nvim
  -- URL: https://github.com/folke/which-key.nvim
  -- Description: A Neovim plugin that displays a popup with possible keybindings of the command you started typing.
  "folke/which-key.nvim",

  event = "VeryLazy", -- Load this plugin on the 'VeryLazy' event

  init = function()
    -- Set the timeout for key sequences
    vim.o.timeout = true
    vim.o.timeoutlen = 300 -- Set the timeout length to 300 milliseconds
  end,

  keys = {
    {
      -- Keybinding to show which-key popup
      "<leader>?",
      function()
        require("which-key").show({ global = false }) -- Show the which-key popup for local keybindings
      end,
    },
  },

  config = function()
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
      { "<C-p>", desc = "hover.nvim (previous source)", mode = { "n" } },
      { "<C-n>", desc = "hover.nvim (next source)", mode = { "n" } },
      -- File/Find operations (Snacks)
      { "<leader>f", group = "🔍 Find/Files" },
      { "<leader>ff", desc = "Files" },
      { "<leader>fg", desc = "Live Grep" },
      { "<leader>fb", desc = "Buffers" },
      { "<leader>fr", desc = "Recent" },
      { "<leader>fc", desc = "Commands" },
      { "<leader>fh", desc = "Help" },
      { "<leader>fG", desc = "Geodata" },
      { "<leader>fd", desc = "Data Files" },
      { "<leader>fD", desc = "Documents" },
      { "<leader>fC", desc = "Code Files" },
      { "<leader>fX", desc = "Configs" },
      { "<leader>st", desc = "📝 Buscar TODOs de todo el proyecto" },
      { "<leader>sT", desc = "📝 Buscar TODOs por palabra clave" },
      { "<leader>fo", desc = "Smart Open" },
      { "<leader>fz", desc = "Zoxide Dirs" },
      
      -- Version control
      { "<leader>g", group = "🐙 Git" },
      
      -- Claude Code, que se ejecuta en un panel de Herdr (claudecode.nvim)
      { "<leader>a", group = "🤖 Claude Code" },
      { "<leader>C", group = "☁️ Colab" },

      -- Development tools
      { "<leader>d", group = "🐛 Depuración" },
      { "<leader>py", group = "🐍 Python" },
      { "<leader>j", group = "🔬 Julia" },
      { "<leader>v", group = "👁️ View/LSP (Markdown)" },
      -- Marksman LSP enhancements (in Obsidian vault)
      { "<leader>vn", desc = "📝 Navigate Markdown Files" },
      { "<leader>vN", desc = "🔍 Search Markdown Content" },
      { "<leader>vr", desc = "🔗 Find References (Snacks)" },
      { "<leader>vs", desc = "🔍 Workspace Symbols (Snacks)" },
      { "<leader>vS", desc = "📑 Document Symbols (Snacks)" },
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
      { "<leader>S", desc = "🗒️ Scratch Buffer" },
      { "<leader>z", group = "🧘 Focus" },
      { "<leader>zz", desc = "Zen Mode" },
      { "<leader>zZ", desc = "Zen Zoom" },
      { "<leader>t", group = "🔧 Toggle" },
      { "<leader>n", group = "🔔 Notifications" },
      { "<leader>w", group = "💾 Save Operations" },
      { "<leader>nh", desc = "History" },
      
      -- Yank/Paste operations
      { "<leader>p", desc = "📋 Pegar desde el historial (después)", mode = { "n", "x" } },
      { "<leader>P", desc = "📋 Pegar desde el historial (antes)", mode = { "n", "x" } },
      { "<leader>y", group = "📋 Historial de copiado" },
      { "<leader>yc", desc = "📋 Clear Yank History" },
      { "<leader>yh", desc = "📋 Show Yank History Count" },
      
      
      -- Research bookmarks and marks (enhanced descriptions with context awareness)
      { "<leader>m", group = "🔖 Research Marks & Bookmarks", mode = { "n", "v" } },
      { "<leader>mr", desc = "📍 Mark: Create New Research Bookmark", mode = { "n", "v" } },
      { "<leader>mb", desc = "◀️  Mark: Jump Back to Previous", mode = { "n", "v" } },
      { "<leader>mj", desc = "⬇️  Mark: Navigate Down to Next", mode = { "n", "v" } },
      { "<leader>mk", desc = "⬆️  Mark: Navigate Up to Previous", mode = { "n", "v" } },
      { "<leader>ml", desc = "📋 Mark: List Bookmarks (Snacks Picker)", mode = { "n", "v" } },
      { "<leader>mf", desc = "📁 Mark: Browse Bookmarked Files (Snacks Picker)", mode = { "n", "v" } },
      { "<leader>mn", desc = "🎯 Mark: Go to Nearest", mode = { "n", "v" } },
      { "<leader>mD", desc = "🗑️  Mark: Delete ALL Bookmarks", mode = { "n", "v" } },
      { "<leader>mp", desc = "📄 Mark: Paste at Last Location", mode = { "n", "v" } },
      { "<leader>mP", desc = "📚 Mark: Paste at All Locations", mode = { "n", "v" } },
      { "<leader>ms", desc = "🎛️  Mark: Selection Mode", mode = { "n", "v" } },
      { "<leader>md", desc = "🧹 Mark: Clear Vim Marks", mode = { "n", "v" } },
      
      -- Enhanced file management (profiler disabled due to conflicts)
      { "<leader>td", desc = "Toggle Dim" },

      -- Citations (per filetype)
      { "<leader>qb", desc = "📖 Abrir bibliografía" },
    })
  end,
}
