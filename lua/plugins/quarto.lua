return {
  -- Treesitter configuration for Quarto syntax highlighting
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      opts.ensure_installed = opts.ensure_installed or {}
      vim.list_extend(opts.ensure_installed, {
        "markdown",
        "markdown_inline",
        "python",
        "r",
        "julia",
        "bash",
        "yaml",
        "json",
        "html",
        "css",
        "javascript",
        "typescript", -- For better OJS support
        "lua",
        "latex",
      })

      -- Configure highlighting for embedded languages
      opts.highlight = opts.highlight or {}
      opts.highlight.enable = true
      opts.highlight.additional_vim_regex_highlighting = { "r", "python", "markdown", "javascript" }
      -- Force enable highlighting even for large files
      opts.highlight.disable = function(lang, buf)
        return false -- Never disable highlighting
      end
      -- Use tree-sitter for better syntax highlighting
      opts.highlight.use_languagetree = true

      return opts
    end,
  },

  { -- requires plugins in lua/plugins/treesitter.lua and lua/plugins/lsp.lua
    -- for complete functionality (language features)
    "quarto-dev/quarto-nvim",
    ft = { "quarto", "qmd" }, -- Support both quarto and qmd filetypes
    dev = false,
    opts = {
      -- Code execution via tmux.lua (direct tmux integration)
      codeRunner = {
        enabled = false, -- Using tmux.lua instead
      },
      lspFeatures = {
        enabled = true,
        languages = { "r", "python", "julia", "bash", "html", "javascript", "ojs" },
        chunks = "all", -- 'curly' or 'all'
        diagnostics = {
          enabled = true,
          triggers = { "BufWritePost" },
        },
        completion = {
          enabled = true,
        },
      },
    },
    dependencies = {
      -- for language features in code cells
      -- configured in lua/plugins/lsp.lua and
      -- added as a nvim-cmp source in lua/plugins/completion.lua
      "jmbuhr/otter.nvim",
      "nvim-treesitter/nvim-treesitter",
    },
    config = function(_, opts)
      require("quarto").setup(opts)

      -- Enhanced keymaps for Quarto with citations and otter
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "quarto", "qmd" }, -- Support both quarto and qmd filetypes
        callback = function()
          local buf = vim.api.nvim_get_current_buf()

          -- Auto-activate otter for embedded languages (safe approach)
          vim.defer_fn(function()
            -- Only activate if buffer is still valid
            if not vim.api.nvim_buf_is_valid(buf) then return end
            local ok_otter, otter = pcall(require, "otter")
            if not ok_otter then return end
            local ok = pcall(otter.activate, { "r", "python", "julia", "bash", "html", "css", "javascript", "typescript", "lua" })
            if ok then
              -- Force syntax refresh for better highlighting
              vim.cmd("syntax sync fromstart")
              pcall(vim.cmd, "TSBufEnable highlight")
            end
          end, 100)

          -- Note: Citation keymaps are now handled by quarto-citations.lua plugin
          -- This avoids timing issues and keeps functionality simple

          -- Bibliography section command
          vim.keymap.set("n", "<leader>qr", function()
            -- Insert bibliography section
            local lines = {
              "",
              "## References",
              "",
              "::: {#refs}",
              ":::",
            }
            vim.api.nvim_put(lines, "l", true, true)
          end, { desc = "Insert References Section", buffer = buf })

          -- Otter keymaps for embedded code highlighting
          vim.keymap.set("n", "<leader>qa", function()
            require("otter").activate({
              "r",
              "python",
              "julia",
              "bash",
              "html",
              "css",
              "javascript",
              "typescript",
              "lua",
            })
          end, { desc = "Activate Otter", buffer = buf })

          vim.keymap.set("n", "<leader>qd", function()
            require("otter").deactivate()
          end, { desc = "Deactivate Otter", buffer = buf })

          vim.keymap.set("n", "<leader>qh", function()
            require("otter").ask_hover()
          end, { desc = "Otter Hover", buffer = buf })

          vim.keymap.set("n", "<leader>qD", function()
            require("otter").ask_definition()
          end, { desc = "Otter Definition", buffer = buf })

          

          -- LSP-based formatting via otter.nvim
          -- Visual: try range formatting; fallback to formatting current chunk
          vim.keymap.set("v", "<leader>qx", function()
            local ok, otter = pcall(require, "otter")
            if not ok then
              vim.notify("otter.nvim no disponible para formatear", vim.log.levels.WARN)
              return
            end
            if otter.ask_range_formatting then
              otter.ask_range_formatting()
              return
            end
            if otter.ask_formatting then
              otter.ask_formatting()
              return
            end
            vim.notify("La API de formateo de otter no está disponible (actualiza otter.nvim)", vim.log.levels.WARN)
          end, { desc = "Formatear selección (LSP via otter)", buffer = buf })

          -- Normal: format current chunk via otter (LSP)
          vim.keymap.set("n", "<leader>qx", function()
            local ok, otter = pcall(require, "otter")
            if not ok then
              vim.notify("otter.nvim no disponible para formatear", vim.log.levels.WARN)
              return
            end
            if otter.ask_formatting then
              otter.ask_formatting()
              return
            end
            if otter.ask_range_formatting then
              otter.ask_range_formatting()
              return
            end
            vim.notify("La API de formateo de otter no está disponible (actualiza otter.nvim)", vim.log.levels.WARN)
          end, { desc = "Formatear chunk actual (LSP via otter)", buffer = buf })

          -- Observable JavaScript specific keymaps (consistent with <leader>c prefix)
          vim.keymap.set("n", "<leader>cv", function()
            -- Insert Observable viewof pattern
            local lines = {
              "",
              "```{ojs}",
              'viewof myInput = html`<input type="range" min=0 max=100 value=50>`',
              "```",
              "",
              "```{ojs}",
              "// React to viewof changes: myInput",
              "```",
              "",
            }
            vim.api.nvim_put(lines, "l", true, true)
            -- Position cursor at viewof line
            vim.cmd("normal! 6k$")
          end, { desc = "Insert Observable viewof Pattern", buffer = buf })

          vim.keymap.set("n", "<leader>cd", function()
            -- Insert D3 import pattern
            local lines = {
              "",
              "```{ojs}",
              "d3 = require('d3@7')",
              "```",
              "",
            }
            vim.api.nvim_put(lines, "l", true, true)
            -- Position cursor after d3 line
            vim.cmd("normal! 2k$")
          end, { desc = "Insert D3 import", buffer = buf })
        end,
      })

      -- Create diagnostic commands for Quarto (safer version)
      vim.api.nvim_create_user_command("QuartoRefresh", function()
        local buf = vim.api.nvim_get_current_buf()

        -- Ensure buffer is valid
        if not vim.api.nvim_buf_is_valid(buf) then
          print("❌ Invalid buffer")
          return
        end

        print("🔄 Safely refreshing Quarto syntax highlighting...")

        -- 1. Gentle filetype refresh
        vim.bo[buf].filetype = "quarto"

        -- 2. Safe otter reactivation
        local ok, otter = pcall(require, "otter")
        if ok then
          -- Don't deactivate, just reactivate (safer)
          vim.defer_fn(function()
            if vim.api.nvim_buf_is_valid(buf) then
              local success = pcall(
                otter.activate,
                { "r", "python", "julia", "bash", "html", "css", "javascript", "typescript", "lua" }
              )
              if success then
                print("🦦 Otter reactivated safely")
                -- Gentle syntax refresh
                pcall(vim.cmd, "syntax sync fromstart")
                pcall(vim.cmd, "TSBufEnable highlight")
                vim.cmd("redraw!")
                print("✅ Quarto highlighting refreshed successfully")
              else
                print("⚠️  Otter reactivation failed")
              end
            end
          end, 300)
        else
          print("❌ Otter not available")
        end
      end, { desc = "Safely refresh Quarto syntax highlighting" })

      vim.api.nvim_create_user_command("QuartoStatus", function()
        local buf = vim.api.nvim_get_current_buf()
        local ft = vim.bo[buf].filetype
        print("Filetype: " .. ft)

        -- Check if otter is loaded
        local otter_ok, _ = pcall(require, "otter")
        print("Otter loaded: " .. tostring(otter_ok))

        -- Check if quarto is loaded
        local quarto_ok, _ = pcall(require, "quarto")
        print("Quarto loaded: " .. tostring(quarto_ok))

        -- Check treesitter parsers
        local ts_ok, ts_parsers = pcall(require, "nvim-treesitter.parsers")
        if ts_ok then
          local quarto_parsers = { "markdown", "python", "r", "julia", "bash" }
          for _, parser in ipairs(quarto_parsers) do
            local has_parser = ts_parsers.has_parser(parser)
            local status = has_parser and "✓" or "✗"
            print("Parser " .. parser .. ": " .. status)
          end
        end
      end, { desc = "Check Quarto setup status" })

      vim.api.nvim_create_user_command("InstallQuartoParsers", function()
        local parsers = {
          "markdown",
          "markdown_inline",
          "python",
          "r",
          "julia",
          "bash",
          "yaml",
          "json",
          "html",
          "css",
          "javascript",
          "typescript",
          "lua",
          "latex",
        }
        for _, parser in ipairs(parsers) do
          vim.cmd("TSInstall " .. parser)
        end
        print("Installing Treesitter parsers for Quarto...")
      end, { desc = "Install Treesitter parsers for Quarto" })

      -- Command to debug code chunk highlighting (safe version)
      vim.api.nvim_create_user_command("QuartoDebugChunks", function()
        local buf = vim.api.nvim_get_current_buf()

        -- Ensure buffer is valid
        if not vim.api.nvim_buf_is_valid(buf) then
          print("❌ Invalid buffer")
          return
        end

        local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)

        print("🔍 Debugging Quarto code chunks...")
        print("Buffer filetype: " .. (vim.bo[buf].filetype or "unknown"))

        -- Find code chunks
        local chunks = {}
        for i, line in ipairs(lines) do
          if line:match("^```%{.*%}") then
            local lang = line:match("^```%{(.-)%}")
            table.insert(chunks, { line = i, lang = lang, content = line })
            print(string.format("📝 Line %d: Found %s chunk: %s", i, lang or "unknown", line))
          elseif line:match("^```$") then
            print(string.format("📝 Line %d: Found chunk end", i))
          end
        end

        -- Check otter status safely
        local ok, otter = pcall(require, "otter")
        if ok then
          print("🦦 Otter is loaded and available")
          -- Try to get otter buffers info safely
          local success, buffers_info = pcall(function()
            return otter.get_otter_buffers and otter.get_otter_buffers() or {}
          end)

          if success and next(buffers_info) then
            print("🦦 Otter has active buffers for embedded languages")
            for lang, info in pairs(buffers_info) do
              local bufnr = type(info) == "table" and info.bufnr or "unknown"
              print(string.format("  - %s: buffer %s", lang, bufnr))
            end
          else
            print("⚠️  Otter has no active buffers - attempting activation...")
            pcall(otter.activate, { "r", "python", "julia", "bash", "javascript", "typescript" })
          end
        else
          print("❌ Otter is not loaded")
        end

        print(string.format("Found %d code chunks in total", #chunks))
      end, { desc = "Safely debug Quarto code chunk highlighting" })

      -- Command to force citations to work
      vim.api.nvim_create_user_command("QuartoCite", function()
        -- Force load citations and execute
        local ok = pcall(require, "plugins.citations")
        if ok then
          vim.schedule(function()
            if _G.find_citations then
              _G.find_citations()
            else
              vim.notify("Citations functions not available even after loading", vim.log.levels.ERROR)
            end
          end)
        else
          vim.notify("Failed to load citations plugin", vim.log.levels.ERROR)
        end
      end, { desc = "Force citations to work" })

      -- Command to debug citations system
      vim.api.nvim_create_user_command("QuartoCitationsStatus", function()
        print("🔍 Debugging Quarto Citations System...")

        -- Check global functions
        print("📚 Global Functions:")
        print("  _G.find_citations:", _G.find_citations and "✅ available" or "❌ not available")
        print("  _G.bib_select:", _G.bib_select and "✅ available" or "❌ not available")

        -- Check if citations plugin is loaded
        local citations_loaded = package.loaded["plugins.citations"] ~= nil
        print("📦 Citations Plugin:", citations_loaded and "✅ loaded" or "❌ not loaded")

        -- Try to manually load if not available
        if not _G.find_citations then
          print("🔄 Attempting to load citations system...")
          local ok, err = pcall(function()
            package.loaded["plugins.citations"] = nil
            require("plugins.citations")
          end)
          if ok then
            print("✅ Citations system loaded successfully")
            print("  _G.find_citations:", _G.find_citations and "✅ now available" or "❌ still not available")
          else
            print("❌ Failed to load citations system:", err)
          end
        end

        -- Check available keymaps
        print("⌨️  Available Citation Keymaps:")
        print("  📚 Global Citations:")
        print("    <leader>cf - Citation Find")
        print("    <leader>cb - Citation Bibliography")
        print("  📝 Quarto Only:")
        print("    <leader>qc - Insert Citation")
        print("    <leader>qb - Select Bibliography")

        -- Check bibliography files
        local bib_files = {
          "~/Dropbox/Notes2025/Mi_biblioteca.bib",
          "~/Dropbox/biblioteca-main/Mi biblioteca/Mi biblioteca.bib",
          "~/Dropbox/cy_colombia/code/biblio.bib",
        }

        print("📖 Bibliography Files:")
        for _, bib_path in ipairs(bib_files) do
          local expanded = vim.fn.expand(bib_path)
          local exists = vim.fn.filereadable(expanded) == 1
          print("  " .. (exists and "✅" or "❌") .. " " .. bib_path)
        end
      end, { desc = "Debug Quarto citations system status" })

      -- OJS-specific commands
      vim.api.nvim_create_user_command("QuartoOJSSnippets", function()
        print("📋 Observable JavaScript Snippets for Quarto:")
        print("  🔤 Variables: myVar = 42")
        print("  🔄 Reactive: cell = myVar * 2")
        print("  👁️  Views: viewof myInput = html`<input type='range' min=0 max=100 value=50>`")
        print("  📊 D3: d3 = require('d3@7')")
        print("  📦 Import: import {chart} from '@d3/bar-chart'")
        print("  🔧 Generators: function* myGenerator() { yield 1; yield 2; }")
        print("  📈 Plot: Plot.plot({marks: [Plot.dot(data, {x: 'x', y: 'y'})]})")
        print("  💾 Data: data = FileAttachment('data.csv').csv({typed: true})")
        print("  📱 Inputs: viewof name = Inputs.text({placeholder: 'Enter name'})")
        print("")
        print("⌨️  Available Keymaps:")
        print("  <leader>cio - Insert OJS code chunk")
        print("  <leader>cv - Insert viewof pattern")
        print("  <leader>cd - Insert D3 import")
      end, { desc = "Show OJS code snippets and patterns" })

      vim.api.nvim_create_user_command("QuartoOJSLibraries", function()
        print("📚 Popular Observable JavaScript Libraries:")
        print("  📊 Plot: Plot = import('https://cdn.jsdelivr.net/npm/@observablehq/plot/+esm')")
        print("  🎨 D3: d3 = require('d3@7')")
        print("  📋 Inputs: import {viewof} from '@observablehq/inputs'")
        print("  🗄️  Arquero: aq = require('arquero@latest')")
        print("  🔢 Simple Statistics: ss = require('simple-statistics@latest')")
        print("  📐 ML Matrix: ml = require('ml-matrix@latest')")
        print("  💾 Apache Arrow: arrow = require('apache-arrow@latest')")
        print("  🎯 Lodash: _ = require('lodash@latest')")
        print("  📊 Vega-Lite: vl = require('vega-lite-api@latest')")
      end, { desc = "Show popular OJS libraries and imports" })

      -- Ensure .qmd files are properly detected as quarto filetype
      vim.api.nvim_create_augroup("QuartoFileTypeDetection", { clear = true })
      vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
        group = "QuartoFileTypeDetection", 
        pattern = "*.qmd",
        callback = function(ev)
          vim.bo[ev.buf].filetype = "quarto"
        end,
      })

      -- Enhanced but stable autocmd for Quarto syntax highlighting
      vim.api.nvim_create_augroup("QuartoEnhancedHighlighting", { clear = true })

      -- Main autocmd for Quarto files (simplified and safer)
      vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
        group = "QuartoEnhancedHighlighting",
        pattern = "*.qmd",
        callback = function(ev)
          local buf = ev.buf

          -- Ensure buffer is valid before proceeding
          if not vim.api.nvim_buf_is_valid(buf) then
            return
          end

          -- Ensure filetype is set
          vim.bo[buf].filetype = "quarto"

          -- Enable syntax features
          vim.wo.conceallevel = 0
          vim.wo.concealcursor = ""

          -- Single, safe otter activation with longer delay
          vim.defer_fn(function()
            -- Double-check buffer is still valid
            if vim.api.nvim_buf_is_valid(buf) then
              local ok, otter = pcall(require, "otter")
              if ok then
                -- Only activate once, safely, including OJS support
                local success = pcall(
                  otter.activate,
                  { "r", "python", "julia", "bash", "html", "css", "javascript", "typescript", "lua" }
                )
                if success then
                  -- Gentle syntax refresh
                  pcall(vim.cmd, "syntax sync fromstart")
                end
              end
            end
          end, 500) -- Longer delay for stability
        end,
      })
    end,
  },

  { -- paste an image from the clipboard or drag-and-drop
    "HakonHarnes/img-clip.nvim",
    event = "BufEnter",
    ft = { "markdown", "quarto", "latex" },
    opts = {
      default = {
        dir_path = "img",
      },
      filetypes = {
        markdown = {
          url_encode_path = true,
          template = "![$CURSOR]($FILE_PATH)",
          drag_and_drop = {
            download_images = false,
          },
        },
        quarto = {
          url_encode_path = true,
          template = "![$CURSOR]($FILE_PATH)",
          drag_and_drop = {
            download_images = false,
          },
        },
      },
    },
    config = function(_, opts)
      require("img-clip").setup(opts)
      vim.keymap.set("n", "<leader>ii", ":PasteImage<cr>", { desc = "insert [i]mage from clipboard" })
    end,
  },

  {
    "jbyuki/nabla.nvim",
    keys = {
      { "<leader>qm", ':lua require"nabla".toggle_virt()<cr>', desc = "toggle [m]ath equations" },
    },
  },
}
