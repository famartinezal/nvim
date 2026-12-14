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
      -- El resaltado lo activa LazyVim por tipo de archivo; las opciones de la rama
      -- antigua de nvim-treesitter (additional_vim_regex_highlighting, etc.) no tenían efecto.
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

          -- Otter se activa solo (lspFeatures) y K y gd ya consultan otter-ls dentro de los
          -- bloques: los atajos <leader>qa, qd, qh y qD los repetían y se quitaron.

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
          end, { desc = "Formatear el bloque actual (LSP con otter)", buffer = buf })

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
        print("📋 Fragmentos de Observable JavaScript para Quarto:")
        print("  🔤 Variables: myVar = 42")
        print("  🔄 Reactivo: cell = myVar * 2")
        print("  👁️  Vistas: viewof myInput = html`<input type='range' min=0 max=100 value=50>`")
        print("  📊 D3: d3 = require('d3@7')")
        print("  📦 Importar: import {chart} from '@d3/bar-chart'")
        print("  🔧 Generadores: function* myGenerator() { yield 1; yield 2; }")
        print("  📈 Gráfico: Plot.plot({marks: [Plot.dot(data, {x: 'x', y: 'y'})]})")
        print("  💾 Datos: data = FileAttachment('data.csv').csv({typed: true})")
        print("  📱 Entradas: viewof name = Inputs.text({placeholder: 'Escribe un nombre'})")
        print("")
        print("⌨️  Atajos disponibles:")
        print("  <leader>io - Insertar bloque de Observable JS")
        print("  <leader>iv - Insertar patrón viewof")
        print("  <leader>id - Insertar importación de D3")
      end, { desc = "Ver fragmentos y patrones de OJS" })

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
      end, { desc = "Ver librerías e importaciones comunes de OJS" })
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
        -- Chat de IA (<leader>aq): sin esto img-clip escribía solo la ruta como texto y Claude
        -- decía «no puedo ver la imagen, solo su ruta». CodeCompanion adjunta como imagen los
        -- enlaces de Markdown al enviar. Ruta absoluta con «/» (en Windows, «\» estorba en
        -- Markdown) y entre <> por si tiene espacios. Las capturas van a la caché local, no a
        -- una carpeta del proyecto ni a OneDrive, y con la fecha y hora como nombre.
        codecompanion = {
          dir_path = vim.fs.joinpath(vim.fn.stdpath("cache"), "imagenes_chat"),
          use_absolute_path = true,
          prompt_for_file_name = false,
          template = function(contexto)
            return "[Imagen](<" .. contexto.file_path:gsub("\\", "/") .. ">)"
          end,
        },
      },
    },
    config = function(_, opts)
      require("img-clip").setup(opts)
      vim.keymap.set("n", "<leader>ii", ":PasteImage<cr>", { desc = "Insertar imagen desde el portapapeles" })
    end,
  },
  -- nabla.nvim (<leader>qm) se quitó el 2026-12-10: dibujaba las ecuaciones incompletas
  -- (sin ∑ ni ȳ) y encima del texto. Las ecuaciones se revisan con F7 (vista previa).
}
