return {
  "NickvanDyke/opencode.nvim",
  dependencies = {
    {
      "folke/snacks.nvim",
      opts = {
        input = { enabled = true },
        picker = { enabled = true },
        terminal = { enabled = true },
      },
    },
  },
  event = "VeryLazy",
  init = function()
    -- Set Claude Sonnet 4.5 as default model (paid tier priority)
    -- Options: claude-sonnet-4-5, claude-sonnet-4, claude-3.7-sonnet
    vim.env.OPENCODE_MODEL = "claude-sonnet-4-5"

    -- Enable auto-reload for files modified by opencode
    vim.o.autoread = true
  end,
  keys = {
    -- Toggle OpenCode terminal
    {
      "<leader>it",
      function()
        require("opencode").toggle()
      end,
      desc = "OpenCode: Toggle terminal",
    },

    -- Interactive ask with context (@this = @selection or @cursor)
    {
      "<leader>ia",
      function()
        require("opencode").ask("@this: ", { submit = true })
      end,
      desc = "OpenCode: Ask with context",
      mode = { "n", "x" },
    },

    -- Ask with interactive input (no auto-submit)
    {
      "<leader>iA",
      function()
        require("opencode").ask()
      end,
      desc = "OpenCode: Ask (type query)",
      mode = { "n", "x" },
    },

    -- Unified prompt/command selector
    {
      "<leader>is",
      function()
        require("opencode").select()
      end,
      desc = "OpenCode: Select action",
      mode = { "n", "x" },
    },

    -- Quick prompts using named prompts
    {
      "<leader>ie",
      function()
        require("opencode").prompt("explain")
      end,
      desc = "OpenCode: Explain code",
      mode = { "n", "x" },
    },
    {
      "<leader>ir",
      function()
        require("opencode").prompt("review")
      end,
      desc = "OpenCode: Review code",
      mode = { "n", "x" },
    },
    {
      "<leader>io",
      function()
        require("opencode").prompt("optimize")
      end,
      desc = "OpenCode: Optimize code",
      mode = { "n", "x" },
    },
    {
      "<leader>iT",
      function()
        require("opencode").prompt("test")
      end,
      desc = "OpenCode: Generate tests",
      mode = { "n", "x" },
    },
    {
      "<leader>id",
      function()
        require("opencode").prompt("diagnostics")
      end,
      desc = "OpenCode: Explain diagnostics",
    },
    {
      "<leader>if",
      function()
        require("opencode").prompt("fix")
      end,
      desc = "OpenCode: Fix issues",
    },
    {
      "<leader>iD",
      function()
        require("opencode").prompt("document")
      end,
      desc = "OpenCode: Add documentation",
      mode = { "n", "x" },
    },

    -- Git integration
    {
      "<leader>ig",
      function()
        require("opencode").prompt("diff")
      end,
      desc = "OpenCode: Review git diff",
    },

    -- Add context to prompt (without submitting)
    {
      "<leader>i+",
      function()
        require("opencode").prompt("@this")
      end,
      desc = "OpenCode: Add to prompt",
      mode = { "n", "x" },
    },

    -- Session management commands
    {
      "<leader>in",
      function()
        require("opencode").command("session_new")
      end,
      desc = "OpenCode: New session",
    },
    {
      "<leader>iS",
      function()
        require("opencode").command("session_share")
      end,
      desc = "OpenCode: Share session",
    },
    {
      "<leader>iI",
      function()
        require("opencode").command("session_interrupt")
      end,
      desc = "OpenCode: Interrupt",
    },
    {
      "<leader>ic",
      function()
        require("opencode").command("session_compact")
      end,
      desc = "OpenCode: Compact session",
    },
    {
      "<leader>iC",
      function()
        require("opencode").command("agent_cycle")
      end,
      desc = "OpenCode: Cycle agent",
    },

    -- Message navigation
    {
      "<M-u>",
      function()
        require("opencode").command("messages_half_page_up")
      end,
      desc = "OpenCode: Scroll up",
    },
    {
      "<M-d>",
      function()
        require("opencode").command("messages_half_page_down")
      end,
      desc = "OpenCode: Scroll down",
    },
    {
      "<M-k>",
      function()
        require("opencode").command("messages_page_up")
      end,
      desc = "OpenCode: Page up",
    },
    {
      "<M-j>",
      function()
        require("opencode").command("messages_page_down")
      end,
      desc = "OpenCode: Page down",
    },

    -- Message editing
    {
      "<leader>iy",
      function()
        require("opencode").command("messages_copy")
      end,
      desc = "OpenCode: Copy last message",
    },
    {
      "<leader>iu",
      function()
        require("opencode").command("messages_undo")
      end,
      desc = "OpenCode: Undo message",
    },
    {
      "<leader>iR",
      function()
        require("opencode").command("messages_redo")
      end,
      desc = "OpenCode: Redo message",
    },
  },
  config = function()
    -- Only serializable values (no functions) can go in vim.g
    -- See: https://github.com/NickvanDyke/opencode.nvim/issues/36
    vim.g.opencode_opts = {
      -- Provider configuration (using snacks.nvim)
      provider = {
        enabled = "snacks",
        snacks = {
          win = {
            position = "right",
            width = 0.50,
            border = "rounded",
            title = " OpenCode ",
            title_pos = "center",
            footer = " <C-q> Ocultar | <C-hjkl> Navegar ",
            footer_pos = "center",
          },
        },
      },

      -- Enhanced prompts (no functions, safe for vim.g)
      prompts = {
        explain = { prompt = "Explain @this in detail considering @env", submit = true },
        review = { prompt = "Review @this for improvements, performance issues, and best practices", submit = true },
        optimize = { prompt = "Optimize @this for better performance and readability", submit = true },
        test = { prompt = "Generate comprehensive tests for @this using @env testing framework", submit = true },
        document = { prompt = "Add clear documentation to @this with examples", submit = true },
        fix = { prompt = "Fix issues in @this considering @diagnostics", submit = true },
        diff = { prompt = "Review @diff and suggest improvements", submit = true },
        translate = { prompt = "Translate @this between Spanish/English maintaining technical accuracy", submit = true },
        analyze = { prompt = "Analyze @this for data science insights in @env", submit = true },
        dataviz = { prompt = "Suggest data visualization for @this using @env plotting libraries", submit = true },
      },
    }

    -- Apply options that contain functions directly on the config module
    -- vim.g cannot store Lua functions (neovim#12544)
    local cfg = require("opencode.config")

    -- Custom @env context (function, must bypass vim.g)
    cfg.opts.contexts = cfg.opts.contexts or {}
    cfg.opts.contexts["@env"] = function(_)
      local ft_map = {
        r = "R environment with data.table, ggplot2",
        python = "Python environment with pandas, numpy, matplotlib",
        julia = "Julia environment with DataFrames.jl",
        lua = "Lua/Neovim environment",
        javascript = "JavaScript/TypeScript with Node.js",
        typescript = "TypeScript with Node.js",
        rust = "Rust environment with cargo",
      }
      local ft = vim.bo.filetype
      return ft_map[ft] or ("Generic " .. ft .. " environment")
    end

    -- Terminal keymaps with functions (must bypass vim.g)
    cfg.opts.provider = cfg.opts.provider or {}
    cfg.opts.provider.snacks = cfg.opts.provider.snacks or {}
    cfg.opts.provider.snacks.win = cfg.opts.provider.snacks.win or {}
    cfg.opts.provider.snacks.win.keys = {
      opencode_hide = {
        "<C-q>",
        function(self)
          self:hide()
        end,
        mode = "t",
        desc = "Ocultar OpenCode",
      },
      nav_h = { "<C-h>", "<C-w>h", mode = "t", desc = "Ventana izquierda" },
      nav_j = { "<C-j>", "<C-w>j", mode = "t", desc = "Ventana abajo" },
      nav_k = { "<C-k>", "<C-w>k", mode = "t", desc = "Ventana arriba" },
      nav_l = { "<C-l>", "<C-w>l", mode = "t", desc = "Ventana derecha" },
    }

    -- Event handlers for OpenCode
    local group = vim.api.nvim_create_augroup("OpenCodeEvents", { clear = true })

    -- Listen for opencode events
    vim.api.nvim_create_autocmd("User", {
      pattern = "OpencodeEvent",
      group = group,
      callback = function(args)
        local event = args.data.event
        if not event then
          return
        end

        local ok, snacks = pcall(require, "snacks")
        local notify = function(msg, level)
          if ok and snacks.notify then
            snacks.notify(msg, { title = "OpenCode", level = level or "info" })
          else
            vim.notify(msg, vim.log.levels[string.upper(level or "info")])
          end
        end

        -- Handle different event types
        if event.type == "session.idle" then
          notify("Response completed", "info")
          if vim.env.TMUX then
            vim.fn.system('tmux display-message "OpenCode: Response ready"')
          end
        elseif event.type == "files.changed" and event.files then
          -- Auto-reload changed files
          for _, file in ipairs(event.files) do
            vim.cmd("checktime " .. vim.fn.fnameescape(file))
          end
          notify("Updated " .. #event.files .. " file(s)", "info")
        elseif event.type == "agent.cycled" then
          local agent = event.agent and event.agent.name or "unknown"
          notify("Agent: " .. agent, "info")
        end
      end,
    })
  end,
}
