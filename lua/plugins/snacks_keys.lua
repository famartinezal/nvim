return {
  -- Override LazyVim default pickers with snacks.picker
  {
    "ibhagwan/fzf-lua",
    keys = {
      { "<leader>,", false }, -- Disable fzf-lua buffer mapping
      { "<leader>:", false }, -- Disable fzf-lua command mapping
      { "<leader>ff", false }, -- Disable fzf-lua files mapping
      { "<leader>fg", false }, -- Disable fzf-lua grep mapping
      { "<leader>fr", false }, -- Disable fzf-lua recent files mapping
      { "<leader>fh", false }, -- Disable fzf-lua help mapping
      { "<leader>fc", false }, -- Disable fzf-lua commands mapping
    },
  },
  
  -- Snacks picker configuration
  {
    name = "snacks-keys",
    dir = vim.fn.stdpath("config"),
    lazy = false,
    priority = 3000,
    config = function()
      -- Set the keymap directly in config to ensure it takes precedence
      local function open_buffers()
        local ok, snacks = pcall(require, 'snacks')
        if ok and snacks.picker and snacks.picker.buffers then
          snacks.picker.buffers({})
          return
        end
        -- Fallback to built-in buffer list
        vim.cmd('ls')
      end
      
      vim.keymap.set("n", "<leader>,", open_buffers, {
        desc = "Buffers (Snacks)",
        noremap = true,
        silent = true,
        nowait = true
      })
      
      -- Add command palette keymap
      local function open_commands()
        local ok, snacks = pcall(require, 'snacks')
        if ok and snacks.picker and snacks.picker.commands then
          snacks.picker.commands({})
          return
        end
        -- Fallback to built-in commands
        vim.cmd('command')
      end
      
      vim.keymap.set("n", "<leader>:", open_commands, {
        desc = "Commands (Snacks)",
        noremap = true,
        silent = true,
        nowait = true
      })
      
      -- Add all common picker keymaps
      local function safe_picker(picker_name, fallback_cmd)
        return function()
          local ok, snacks = pcall(require, 'snacks')
          if ok and snacks.picker and snacks.picker[picker_name] then
            snacks.picker[picker_name]({})
          elseif fallback_cmd then
            vim.cmd(fallback_cmd)
          else
            vim.notify("Snacks.picker." .. picker_name .. " not available", vim.log.levels.WARN)
          end
        end
      end
      
      -- File pickers
      vim.keymap.set("n", "<leader>ff", safe_picker("files", "FzfLua files"), {
        desc = "Find Files (Snacks)",
        silent = true
      })
      
      vim.keymap.set("n", "<leader>fg", safe_picker("grep", "FzfLua live_grep"), {
        desc = "Live Grep (Snacks)", 
        silent = true
      })
      
      vim.keymap.set("n", "<leader>fr", safe_picker("recent", "FzfLua oldfiles"), {
        desc = "Recent Files (Snacks)",
        silent = true
      })
      
      vim.keymap.set("n", "<leader>fh", safe_picker("help", "FzfLua help_tags"), {
        desc = "Help Tags (Snacks)",
        silent = true
      })
      
      vim.keymap.set("n", "<leader>fc", safe_picker("commands", "FzfLua commands"), {
        desc = "Commands (Snacks)",
        silent = true
      })
    end,
  },
}
