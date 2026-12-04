return {
  -- LuaSnip snippet engine
  {
    "L3MON4D3/LuaSnip",
    build = vim.fn.executable("make") == 1 and "make install_jsregexp" or nil,
    dependencies = {
      -- Friendly snippets collection
      {
        "rafamadriz/friendly-snippets",
        config = function()
          require("luasnip.loaders.from_vscode").lazy_load()
        end,
      },
    },
    opts = {
      history = true,
      delete_check_events = "TextChanged",
    },
    keys = {
      {
        "<tab>",
        function()
          return require("luasnip").jumpable(1) and "<Plug>luasnip-jump-next" or "<tab>"
        end,
        expr = true,
        silent = true,
        mode = "i",
      },
      {
        "<tab>",
        function()
          require("luasnip").jump(1)
        end,
        mode = "s",
      },
      {
        "<s-tab>",
        function()
          require("luasnip").jump(-1)
        end,
        mode = { "i", "s" },
      },
    },
    config = function(_, opts)
      local ls = require("luasnip")
      ls.setup(opts)
      
      -- Load custom snippets
      local carpeta = require("config.rutas").config .. "/snippets"
      require("luasnip.loaders.from_lua").load({ paths = carpeta })
      
      -- Set up snippet loading priority
      ls.filetype_extend("quarto", {"markdown", "python", "r"})
      ls.filetype_extend("rmd", {"r", "markdown"})
      ls.filetype_extend("tex", {"latex"})
      
      -- Auto-reload snippets when edited
      vim.api.nvim_create_autocmd("BufWritePost", {
        pattern = carpeta .. "/*.lua",
        callback = function()
          require("luasnip.loaders.from_lua").load({ paths = carpeta })
          print("🔄 Snippets reloaded")
        end,
      })
      
      -- Debug command for snippets
      vim.api.nvim_create_user_command("SnippetTest", function()
        local ft = vim.bo.filetype
        print("🔍 Snippet Debug Info:")
        print("  Current filetype: " .. ft)
        print("  LuaSnip available: " .. (require("luasnip") and "✅" or "❌"))
        
        -- Try to list available snippets
        local ls = require("luasnip")
        local snippets = ls.get_snippets(ft)
        if snippets and #snippets > 0 then
          print("  📝 Available snippets for " .. ft .. ":")
          for _, snippet in ipairs(snippets) do
            print("    - " .. snippet.trigger)
          end
        else
          print("  ⚠️ No snippets found for filetype: " .. ft)
        end
        
        -- Force reload
        print("  🔄 Reloading snippets...")
        require("luasnip.loaders.from_lua").load({ paths = "~/.config/nvim/snippets/" })
        print("  ✅ Reload complete")
      end, { desc = "Test and debug snippets" })
      
      -- Manual reload command
      vim.api.nvim_create_user_command("SnippetReload", function()
        require("luasnip.loaders.from_lua").load({ paths = "~/.config/nvim/snippets/" })
        print("🔄 Snippets manually reloaded")
      end, { desc = "Manually reload snippets" })
    end,
  },
}