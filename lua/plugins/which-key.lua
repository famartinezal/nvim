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
    local wk = require("which-key")
    
    -- Register optimized groups (clean descriptions, consistent icons)
    wk.add({
      -- Hover helpers
      { "<C-p>", desc = "hover.nvim (previous source)", mode = { "n" } },
      { "<C-n>", desc = "hover.nvim (next source)", mode = { "n" } },
      -- File/Find operations (FzfLua primary)
      { "<leader>f", group = "🔍 Find/Files" },
      { "<leader>ff", desc = "Files" },
      { "<leader>fg", desc = "Live Grep" },
      { "<leader>fb", desc = "Buffers" },
      { "<leader>fr", desc = "Recent" },
      { "<leader>fc", desc = "Commands" },
      { "<leader>fh", desc = "Help" },
      { "<leader>f@", desc = "PDF Citations" },
      { "<leader>fG", desc = "Geodata" },
      { "<leader>fd", desc = "Data Files" },
      { "<leader>fD", desc = "Documents" },
      { "<leader>fC", desc = "Code Files" },
      { "<leader>fX", desc = "Configs" },
      { "<leader>st", desc = "📝 TODOs (All) - Snacks" },
      { "<leader>sT", desc = "📝 TODOs by Keyword - Snacks" },
      { "<leader>fo", desc = "Smart Open" },
      { "<leader>fz", desc = "Zoxide Dirs" },
      
      -- Version control
      { "<leader>g", group = "🐙 Git" },
      
      -- AI Assistant (claudecode.nvim)
      { "<leader>a", group = "🤖 Claude Code" },
      { "<leader>ac", desc = "Toggle Claude" },
      { "<leader>af", desc = "Focus Claude" },
      { "<leader>ar", desc = "Resume Claude" },
      { "<leader>aC", desc = "Continue Claude" },
      { "<leader>am", desc = "Select Claude model" },
      { "<leader>ab", desc = "Add current buffer" },
      { "<leader>as", desc = "Send to Claude", mode = { "n", "v" } },
      { "<leader>aa", desc = "Accept diff" },
      { "<leader>ad", desc = "Deny diff" },
      { "<leader>at", desc = "Continue recent conversation" },
      { "<leader>av", desc = "Verbose logging" },

      -- Codex prompts
      { "<leader>I", group = "🤖 Codex" },
      { "<leader>Ia", desc = "Codex: Toggle chat" },
      { "<leader>Ii", desc = "Codex: Explicar código" },
      { "<leader>Ir", desc = "Codex: Revisar código" },
      { "<leader>It", desc = "Codex: Generar tests" },
      { "<leader>Ic", desc = "Codex: Commit message" },

      -- OpenCode specific keymaps
      { "<leader>i", group = "🤖 OpenCode AI" },
      { "<leader>it", desc = "OpenCode: Toggle terminal" },
      { "<leader>iA", desc = "OpenCode: Ask (interactive)" },
      { "<leader>ia", desc = "OpenCode: Ask about cursor/selection" },
      { "<leader>ie", desc = "OpenCode: Explain this code" },
      { "<leader>ir", desc = "OpenCode: Review code" },
      { "<leader>iR", desc = "OpenCode: Refactor code" },
      { "<leader>id", desc = "OpenCode: Debug with diagnostics" },
      { "<leader>i+", desc = "OpenCode: Add to prompt" },
      { "<leader>in", desc = "OpenCode: New session" },
      { "<leader>iH", desc = "OpenCode: Share session" },
      { "<leader>iI", desc = "OpenCode: Interrupt session" },
      { "<leader>iC", desc = "OpenCode: Cycle agent" },
      { "<leader>iS", desc = "OpenCode: Select prompt" },
      { "<leader>ig", desc = "OpenCode: Review git diff" },

      -- Development tools
      { "<leader>d", group = "🐛 Debug" },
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
      { "<leader>q", group = "📊 Quarto & Quickfix" },
      { "<leader>qx", desc = "Format Code" },
      -- Quickfix operations (quicker.nvim)
      { "<leader>qq", desc = "Toggle Quickfix List" },
      { "<leader>qQ", desc = "Toggle Location List" },
      { "<leader>qc", desc = "Close Quickfix List" },
      { "<leader>qo", desc = "Open Quickfix List" },
      { "<leader>qn", desc = "Next Quickfix Entry" },
      { "<leader>qp", desc = "Previous Quickfix Entry" },
      { "<leader>qf", desc = "First Quickfix Entry" },
      { "<leader>ql", desc = "Last Quickfix Entry" },
      { "<leader>qe", desc = "Export Quickfix List" },
      { "<leader>qE", desc = "Export Quickfix (Research Format)" },
      { "<leader>qg", desc = "Grep Word to Quickfix" },
      { "<leader>qH", desc = "Show Quicker Help" },
      { "<leader>qP", desc = "Enhanced Quickfix Picker" },
      
      -- Code execution (TMUX integration)
      { "<leader>c", group = "💻 Code Execution & Creation" },
      { "<leader>ci", group = "📝 Insert Code Elements" },
      { "<leader>cim", desc = "📦 Insert New Markdown Code Cell" },
      { "<leader>cx", group = "▶️ Execute Code via TMUX" },
      { "<leader>cxc", desc = "🏃 Execute Current Code Cell" },
      { "<leader>cxl", desc = "📏 Execute Current Line Only" },
      { "<leader>cxs", desc = "🎯 Execute Selected Text/Code" },
      { "<leader>cxp", desc = "📄 Execute Entire Paragraph" },
      { "<leader>cxb", desc = "📚 Load Standard Libraries (Python/R)" },
      { "<leader>cxi", desc = "🚀 Initialize REPL Environment" },
      
      -- Snacks features
      { "<leader>S", desc = "🗒️ Scratch Buffer" },
      { "<leader>z", group = "🧘 Focus" },
      { "<leader>zz", desc = "Zen Mode" },
      { "<leader>zZ", desc = "Zen Zoom" },
      { "<leader>t", group = "🔧 Toggle/Tmux" },
      { "<leader>tn", desc = "Line Numbers" },
      { "<leader>tr", desc = "Relative Numbers" },
      { "<leader>ts", desc = "Spell Check" },
      { "<leader>tw", desc = "Word Wrap" },
      { "<leader>tH", desc = "Highlight Search" },
      { "<leader>th", desc = "Tmux: Navigate Left" },
      { "<leader>tj", desc = "Tmux: Navigate Down" },
      { "<leader>tk", desc = "Tmux: Navigate Up" },
      { "<leader>tl", desc = "Tmux: Navigate Right" },
      { "<leader>n", group = "🔔 Notifications" },
      { "<leader>w", group = "💾 Save Operations" },
      { "<leader>nh", desc = "History" },
      
      -- Yank/Paste operations
      { "<leader>p", desc = "📋 Paste: Show Yank History", mode = { "n", "x" } },
      { "<leader>P", desc = "📋 Paste: Show Yank History (Before)", mode = { "n", "x" } },
      { "<leader>y", group = "📋 Yank Operations" },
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
      { "<leader>tb", desc = "📚 Insert LaTeX Citation" },
      { "<leader>ty", desc = "📚 Insert Typst Citation" },
      { "<leader>qc", desc = "📚 Insert Citation (Markdown/Quarto)" },
      { "<leader>qb", desc = "📖 Open Bibliography" },
    })
  end,
}
