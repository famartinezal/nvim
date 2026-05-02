-- Comprehensive Typst language support: syntax, LSP, formatting, snippets, and preview

return {
  -- Syntax highlighting and filetype detection
  {
    "kaarmu/typst.vim",
    ft = { "typst" },
    config = function()
      -- Enhanced filetype detection for .typ files
      vim.filetype.add({
        extension = {
          typ = "typst",
        },
        pattern = {
          [".*%.typ$"] = "typst",
        },
      })
    end,
  },

  -- Treesitter support for better syntax highlighting
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = { "typst" },
    },
  },

  -- LSP: tinymist (modern Typst language server) with comprehensive settings
  {
    "neovim/nvim-lspconfig",
    ft = { "typst" },
    opts = {
      servers = {
        tinymist = {
          offset_encoding = "utf-8",
          settings = {
            exportPdf = "onSave", -- Export PDF on save (better performance than onType)
            formatterMode = "typstyle", -- Use typstyle formatter if available
            semanticTokens = "enable", -- Better syntax highlighting
            inlayHints = {
              parameterNames = true,
              functionReturn = true,
            },
            completion = {
              postfix = true, -- Enable postfix completion
              path = true,    -- Enable path completion
            },
            diagnostics = {
              enable = true,
              delay = 500, -- Delay before showing diagnostics
            },
          },
        },
      },
    },
    config = function(_, opts)
      -- Configure tinymist only if available
      if vim.fn.executable("tinymist") == 1 then
        require("lspconfig").tinymist.setup(opts.servers.tinymist or {})
      else
        vim.notify("tinymist not found. Install with: cargo install --git https://github.com/Myriad-Dreamin/tinymist", vim.log.levels.WARN)
      end

      -- Enhanced Typst compilation and watching
      local typst_state = {}

      local function get_typst_paths()
        local buf = vim.api.nvim_get_current_buf()
        local file = vim.api.nvim_buf_get_name(buf)
        if file == "" or not file:match("%.typ$") then
          vim.notify("Not a Typst file", vim.log.levels.ERROR)
          return nil
        end
        local dir = vim.fn.fnamemodify(file, ":h")
        local basename = vim.fn.fnamemodify(file, ":t:r")
        return {
          source = file,
          pdf = dir .. "/" .. basename .. ".pdf",
          dir = dir,
          basename = basename,
          buf = buf
        }
      end

      local function typst_compile()
        local paths = get_typst_paths()
        if not paths then return end
        
        vim.notify("Compiling " .. paths.basename .. ".typ...", vim.log.levels.INFO)
        
        vim.fn.jobstart({ "typst", "compile", paths.source, paths.pdf }, {
          cwd = paths.dir,
          on_exit = function(_, code)
            if code == 0 then
              vim.notify("✓ " .. paths.basename .. ".pdf compiled successfully", vim.log.levels.INFO)
            else
              vim.notify("✗ Compilation failed", vim.log.levels.ERROR)
            end
          end,
          on_stderr = function(_, data)
            if data and #data > 0 then
              local errors = table.concat(data, "\n")
              if vim.trim(errors) ~= "" then
                vim.notify("Compilation errors:\n" .. errors, vim.log.levels.ERROR)
              end
            end
          end,
        })
      end

      local function typst_watch_start()
        local paths = get_typst_paths()
        if not paths then return end
        
        if typst_state[paths.buf] and typst_state[paths.buf].job then
          local job = typst_state[paths.buf].job
          if vim.fn.jobwait({ job }, 0)[1] == -1 then
            vim.notify("Watch already running for " .. paths.basename, vim.log.levels.WARN)
            return
          end
        end

        vim.notify("Starting watch for " .. paths.basename .. ".typ", vim.log.levels.INFO)
        
        local job = vim.fn.jobstart({ "typst", "watch", paths.source, paths.pdf }, {
          cwd = paths.dir,
          detach = true,
          on_stdout = function(_, data)
            if data and #data > 0 then
              local lines = {}
              for _, line in ipairs(data) do
                local trimmed = vim.trim(line)
                if trimmed ~= "" and not trimmed:match("^%s*$") then
                  table.insert(lines, trimmed)
                end
              end
              if #lines > 0 then
                local output = table.concat(lines, " ")
                if output:match("compiled successfully") then
                  vim.notify("✓ Typst compiled successfully", vim.log.levels.INFO)
                else
                  vim.notify("📝 " .. output, vim.log.levels.INFO)
                end
              end
            end
          end,
          on_stderr = function(_, data)
            if data and #data > 0 then
              local lines = {}
              for _, line in ipairs(data) do
                local trimmed = vim.trim(line)
                if trimmed ~= "" and not trimmed:match("^%s*$") then
                  -- Skip initial watch setup messages
                  if not trimmed:match("^watching ") and not trimmed:match("^writing to ") then
                    table.insert(lines, trimmed)
                  end
                end
              end
              if #lines > 0 then
                local output = table.concat(lines, " ")
                -- Handle compilation status messages
                if output:match("compiled successfully") then
                  vim.notify("✓ Typst compiled successfully", vim.log.levels.INFO)
                elseif output:match("compiling") then
                  vim.notify("🔄 Compiling...", vim.log.levels.INFO)
                elseif output:match("error") or output:match("Error") then
                  vim.notify("✗ " .. output, vim.log.levels.ERROR)
                else
                  -- Only show non-routine messages
                  if not output:match("^%[%d%d:%d%d:%d%d%]") then
                    vim.notify("📄 " .. output, vim.log.levels.INFO)
                  end
                end
              end
            end
          end,
        })
        
        if job > 0 then
          typst_state[paths.buf] = { job = job, paths = paths }
        end
      end

      local function typst_watch_stop()
        local paths = get_typst_paths()
        if not paths then return end
        
        local state = typst_state[paths.buf]
        if state and state.job then
          pcall(vim.fn.jobstop, state.job)
          typst_state[paths.buf] = nil
          vim.notify("Stopped watch for " .. paths.basename, vim.log.levels.INFO)
        else
          vim.notify("No watch running for " .. paths.basename, vim.log.levels.WARN)
        end
      end

      local function typst_watch_toggle()
        local paths = get_typst_paths()
        if not paths then return end
        
        local state = typst_state[paths.buf]
        if state and state.job and vim.fn.jobwait({ state.job }, 0)[1] == -1 then
          typst_watch_stop()
        else
          typst_watch_start()
        end
      end

      local function typst_open_pdf()
        local paths = get_typst_paths()
        if not paths then return end
        
        if vim.fn.filereadable(paths.pdf) == 0 then
          vim.notify("PDF not found. Compile first with :TypstCompile", vim.log.levels.ERROR)
          return
        end
        
        -- Cross-platform PDF opening
        local open_cmd = nil
        if vim.fn.has("mac") == 1 then
          open_cmd = { "open", paths.pdf }
        elseif vim.fn.has("unix") == 1 then
          open_cmd = { "xdg-open", paths.pdf }
        elseif vim.fn.has("win32") == 1 then
          open_cmd = { "start", paths.pdf }
        end
        
        if open_cmd then
          vim.fn.jobstart(open_cmd, { detach = true })
          vim.notify("Opened " .. paths.basename .. ".pdf", vim.log.levels.INFO)
        else
          vim.notify("Unable to open PDF on this platform", vim.log.levels.ERROR)
        end
      end

      -- User commands
      vim.api.nvim_create_user_command("TypstCompile", typst_compile, { desc = "Compile current Typst file to PDF" })
      vim.api.nvim_create_user_command("TypstWatchStart", typst_watch_start, { desc = "Start watching Typst file" })
      vim.api.nvim_create_user_command("TypstWatchStop", typst_watch_stop, { desc = "Stop watching Typst file" })
      vim.api.nvim_create_user_command("TypstWatchToggle", typst_watch_toggle, { desc = "Toggle Typst watch" })
      vim.api.nvim_create_user_command("TypstOpen", typst_open_pdf, { desc = "Open compiled PDF" })

      -- Keymaps for Typst files
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "typst",
        callback = function()
          local buf = vim.api.nvim_get_current_buf()
          local opts = { buffer = buf, silent = true }
          vim.keymap.set("n", "<leader>tc", typst_compile, vim.tbl_extend("force", opts, { desc = "Typst: Compile to PDF" }))
          vim.keymap.set("n", "<leader>tw", typst_watch_toggle, vim.tbl_extend("force", opts, { desc = "Typst: Toggle Watch" }))
          vim.keymap.set("n", "<leader>to", typst_open_pdf, vim.tbl_extend("force", opts, { desc = "Typst: Open PDF" }))

          -- Citation keymap (ensures it loads after which-key)
          if _G.InsertCitation then
            vim.keymap.set("n", "<leader>ty", _G.InsertCitation, vim.tbl_extend("force", opts, { desc = "Insert Typst Citation (#cite(<key>))" }))
          end
        end,
      })
    end,
  },

  -- Live preview (requires deno + typst-preview server)
  {
    "chomosuke/typst-preview.nvim",
    ft = { "typst" },
    build = function()
      pcall(function() require("typst-preview").update() end)
    end,
    opts = {
      -- Use the built-in server; adjust port if needed
      get_open_cmd = function(url) return { "xdg-open", url } end,
    },
    keys = {
      { "<leader>tp", function()
          -- Try Lua API first
          local ok_mod, tp = pcall(require, 'typst-preview')
          if ok_mod and type(tp.toggle) == 'function' then tp.toggle(); return end
          -- Fallback to commands: try Toggle, else Open (but not both)
          local ok_toggle = pcall(vim.cmd, 'TypstPreviewToggle')
          if ok_toggle then return end
          pcall(vim.cmd, 'TypstPreview')
        end, desc = "Typst: Toggle Preview" },
      -- NOTE: Follow-cursor intentionally disabled (no mapping)
    },
  },

  -- TypstWatch keys removed (feature disabled)
}
