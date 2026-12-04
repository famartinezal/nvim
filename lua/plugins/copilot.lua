return {
  "zbirenbaum/copilot.lua",
  event = "VeryLazy", -- start by default after startup
  cmd = { "Copilot", "CopilotPanel" },
  -- Be explicit to ensure setup runs
  config = function(_, opts)
    require("copilot").setup(opts)
  end,
  opts = {
    panel = {
      enabled = true,
      auto_refresh = false,
      keymap = {
        jump_prev = "[[",
        jump_next = "]]",
        accept = "<CR>",
        refresh = "gr",
        open = "<M-CR>",
      },
    },
    suggestion = {
      enabled = true,
      auto_trigger = true,
      debounce = 30,
      hide_during_completion = true,
      keymap = {
        accept = "<C-y>",
        accept_word = false,
        accept_line = false,
        next = "<M-]>",
        prev = "<M-[>",
        dismiss = "<C-]>",
      },
    },
    -- Configure when Copilot should attach
    server_opts_overrides = {
      settings = {
        advanced = {
          listCount = 10, -- Number of completions to fetch
          inlineSuggestCount = 3, -- Number of inline suggestions
        }
      }
    },
    -- should_attach function for fine-grained control
    should_attach = function(buf)
      -- Get buffer info
      local bufname = vim.api.nvim_buf_get_name(buf)
      local filetype = vim.api.nvim_buf_get_option(buf, "filetype")
      local buftype = vim.api.nvim_buf_get_option(buf, "buftype")
      
      -- Don't attach to special buffer types
      if buftype ~= "" then
        return false
      end

      -- No enviar a Copilot las carpetas privadas de la bóveda
      if require("config.rutas").es_privado(bufname) then
        return false
      end
      
      -- Don't attach to certain filetypes
      local disabled_filetypes = {
        "copilot-chat",
        "TelescopePrompt",
        "fzf",
        "help",
        "man",
        "qf", -- quickfix
        "oil", -- oil.nvim file browser
      }
      
      if vim.tbl_contains(disabled_filetypes, filetype) then
        return false
      end
      
      -- Don't attach to very large files (performance)
      local max_filesize = 100 * 1024 -- 100 KB
      local ok, stats = pcall(vim.loop.fs_stat, bufname)
      if ok and stats and stats.size > max_filesize then
        return false
      end
      
      -- Don't attach to certain paths
      local disabled_paths = {
        "/tmp/",
        ".git/",
        "node_modules/",
        ".env",
      }
      
      for _, path in ipairs(disabled_paths) do
        if bufname:find(path, 1, true) then
          return false
        end
      end
      
      -- Enable for all other cases
      return true
    end,
    filetypes = {
      ["*"] = true,
      -- Explicitly enable for common development files
      lua = true,
      python = true,
      javascript = true,
      typescript = true,
      rust = true,
      go = true,
      c = true,
      cpp = true,
      java = true,
      markdown = true,
      -- Disable for specific types if needed
      ["copilot-chat"] = false,
      gitcommit = false,
      TelescopePrompt = false,
    },
  },
}
