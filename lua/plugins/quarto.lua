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
      -- El código se ejecuta con config/consola.lua; otter se activa solo, con lspFeatures
      codeRunner = {
        enabled = false,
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

          -- Bibliography section command
          vim.keymap.set("n", "<leader>iR", function()
            -- Insert bibliography section
            local lines = {
              "",
              "## Referencias",
              "",
              "::: {#refs}",
              ":::",
            }
            vim.api.nvim_put(lines, "l", true, true)
          end, { desc = "Insertar sección de referencias", buffer = buf })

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
          end, { desc = "Activar Otter", buffer = buf })

          vim.keymap.set("n", "<leader>qd", function()
            require("otter").deactivate()
          end, { desc = "Desactivar Otter", buffer = buf })

          vim.keymap.set("n", "<leader>qh", function()
            require("otter").ask_hover()
          end, { desc = "Consultar documentación (Otter)", buffer = buf })

          vim.keymap.set("n", "<leader>qD", function()
            require("otter").ask_definition()
          end, { desc = "Ir a la definición (Otter)", buffer = buf })

          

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
          vim.keymap.set("n", "<leader>iv", function()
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
          end, { desc = "Insertar patrón viewof de Observable", buffer = buf })

          vim.keymap.set("n", "<leader>id", function()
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
          end, { desc = "Insertar importación de D3", buffer = buf })
        end,
      })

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
        print("  <leader>io - Insertar bloque de Observable JS")
        print("  <leader>iv - Insertar patrón viewof")
        print("  <leader>id - Insertar importación de D3")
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
      vim.keymap.set("n", "<leader>ii", ":PasteImage<cr>", { desc = "Insertar imagen desde el portapapeles" })
    end,
  },

  {
    "jbyuki/nabla.nvim",
    keys = {
      { "<leader>qm", ':lua require"nabla".toggle_virt()<cr>', desc = "Mostrar u ocultar ecuaciones" },
    },
  },
}
