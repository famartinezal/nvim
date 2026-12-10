-- Enhanced Syntax Highlighting for Citations and Cross-References
-- Provides syntax highlighting for LaTeX, Markdown/Quarto, and Typst citations

return {
  {
    name = "syntax-enhancements",
    dir = vim.fn.stdpath("config"),
    lazy = false,
    priority = 500,
    dependencies = {},
    config = function()
      -- Define highlight groups for citations and cross-references
      local function setup_highlight_groups()
        -- Citation highlight groups
        vim.api.nvim_set_hl(0, "CitationKey", { fg = "#059669", bold = true }) -- Green, bold
        vim.api.nvim_set_hl(0, "CitationBracket", { fg = "#22C55E" }) -- Green
        vim.api.nvim_set_hl(0, "CrossReference", { fg = "#DC2626", italic = true }) -- Red, italic
        vim.api.nvim_set_hl(0, "ReferenceLabel", { fg = "#EA580C", underline = true }) -- Orange, underline
        vim.api.nvim_set_hl(0, "CitationCommand", { fg = "#1D4ED8", bold = true }) -- Blue, bold
      end

      -- Setup syntax highlighting for different file types
      -- matchadd pertenece a la ventana y se acumulaba cada vez que corría FileType
      -- (por ejemplo, al recargar con :e). Se borran primero las coincidencias anteriores.
      local function limpiar_resaltado()
        for _, id in ipairs(vim.w.resaltado_citas or {}) do
          pcall(vim.fn.matchdelete, id)
        end
        vim.w.resaltado_citas = {}
      end
      local function agregar(grupo, patron)
        local ids = vim.w.resaltado_citas or {}
        ids[#ids + 1] = vim.fn.matchadd(grupo, patron)
        vim.w.resaltado_citas = ids
      end

      local function setup_syntax_highlighting()
        -- LaTeX syntax enhancements
        vim.api.nvim_create_autocmd("FileType", {
          pattern = { "tex", "latex" },
          callback = function()
            limpiar_resaltado()

            -- Citation commands: \cite{key}, \citep{key}, \citet{key}, etc.
            agregar(
              "CitationCommand",
              "\\\\\\(cite\\|citep\\|citet\\|citealt\\|citealp\\|citeauthor\\|citeyear\\|shortcite\\)"
            )
            agregar("CitationBracket", "{\\|}")
            agregar("CitationKey", "\\\\cite[pt]\\?{\\zs[^}]\\+\\ze}")

            -- Reference commands: \ref{}, \autoref{}, \cref{}, \eqref{}
            agregar("CitationCommand", "\\\\\\(ref\\|autoref\\|cref\\|Cref\\|eqref\\|pageref\\)")
            agregar(
              "CrossReference",
              "\\\\\\(ref\\|autoref\\|cref\\|Cref\\|eqref\\|pageref\\){\\zs[^}]\\+\\ze}"
            )

            -- Label commands: \label{}
            agregar("CitationCommand", "\\\\label")
            agregar("ReferenceLabel", "\\\\label{\\zs[^}]\\+\\ze}")

            -- Special LaTeX citation packages
            agregar("CitationCommand", "\\\\\\(textcite\\|parencite\\|footcite\\|fullcite\\|nocite\\)")
            agregar(
              "CitationKey",
              "\\\\\\(textcite\\|parencite\\|footcite\\|fullcite\\|nocite\\){\\zs[^}]\\+\\ze}"
            )
          end,
        })

        -- Markdown/Quarto syntax enhancements
        vim.api.nvim_create_autocmd("FileType", {
          pattern = { "markdown", "quarto", "rmd" },
          callback = function()
            limpiar_resaltado()

            -- matchadd no distingue texto de código: los patrones deben ser propios de las
            -- citas. Antes pintaba todos los [ ] y cualquier «@algo», y ensuciaba las celdas
            -- (p. ej. require('d3@7') o data = [ ... ] en JavaScript).
            -- Citas entre corchetes: [@key], [-@key], [@key1; @key2, p. 4]
            agregar("CitationBracket", "\\[\\ze-\\?@\\w")
            agregar("CitationBracket", "\\[-\\?@\\w[^\\]]*\\zs\\]")
            agregar("CitationKey", "\\%(\\[-\\?\\|;\\s*-\\?\\)\\zs@\\w[[:alnum:]_:.-]*\\w")

            -- Cross-references: @fig-, @tbl-, @eq-, @sec-
            agregar("CrossReference", "@\\(fig\\|tbl\\|eq\\|sec\\|lst\\)-[a-zA-Z0-9_-]\\+")

            -- Citas en el texto («según @smith2020»): solo tras una palabra y un espacio, para
            -- no pintar d3@7, obj@slot de R, correos ni decoradores de Python (@property)
            agregar("CitationKey", "\\S\\s\\+\\zs@\\w[[:alnum:]_:.-]*\\w")

            -- Reference links: [text](#label)
            agregar("ReferenceLabel", "(#[a-zA-Z0-9_-]\\+)")
          end,
        })

        -- Typst syntax enhancements
        vim.api.nvim_create_autocmd("FileType", {
          pattern = { "typst" },
          callback = function()
            limpiar_resaltado()

            -- Citations: #cite("key"), #cite(label("key"))
            agregar("CitationCommand", "#cite")
            agregar("CitationBracket", "(\\|)")
            agregar("CitationKey", '#cite(\\s*"\\zs[^"]\\+\\ze"')
            agregar("CitationKey", '#cite(\\s*label(\\s*"\\zs[^"]\\+\\ze"')

            -- References: #ref(), @label
            agregar("CitationCommand", "#ref")
            agregar("CrossReference", "#ref(\\s*<\\zs[^>]\\+\\ze>")
            agregar("CrossReference", "@[a-zA-Z0-9_-]\\+")

            -- Labels: #label()
            agregar("CitationCommand", "#label")
            agregar("ReferenceLabel", '#label(\\s*"\\zs[^"]\\+\\ze"')
            agregar("ReferenceLabel", "#label(\\s*<\\zs[^>]\\+\\ze>")

            -- Bibliography: #bibliography()
            agregar("CitationCommand", "#bibliography")
          end,
        })
      end

      -- Enhanced citation detection and completion
      local function setup_citation_features()
        -- Custom text objects for citations
        vim.api.nvim_create_autocmd("FileType", {
          pattern = { "tex", "latex", "markdown", "quarto", "rmd", "typst" },
          callback = function()
            local buf = vim.api.nvim_get_current_buf()

            -- Text object for citation keys (ic, ac for inner/around citation)
            vim.keymap.set({ "x", "o" }, "ic", function()
              local filetype = vim.bo.filetype
              local patterns = {
                tex = "\\\\cite[^{]*{\\zs[^}]*\\ze}",
                latex = "\\\\cite[^{]*{\\zs[^}]*\\ze}",
                markdown = "\\[@\\zs[^\\]]*\\ze\\]",
                quarto = "\\[@\\zs[^\\]]*\\ze\\]",
                rmd = "\\[@\\zs[^\\]]*\\ze\\]",
                typst = '#cite(\\s*"\\zs[^"]*\\ze"',
              }

              local pattern = patterns[filetype] or patterns.markdown
              vim.fn.search(pattern, "bc")
              vim.cmd("normal! v")
              vim.fn.search(pattern, "ce")
            end, { buffer = buf, desc = "Inner citation key" })

            -- Keymap to jump to bibliography from citation
            vim.keymap.set("n", "gb", function()
              local word = vim.fn.expand("<cword>")
              if word and word ~= "" then
                local bib_file = require("config.rutas").bibliografia
                if vim.fn.filereadable(bib_file) == 1 then
                  vim.cmd("edit " .. bib_file)
                  vim.fn.search("@.*{" .. word)
                  vim.notify("📚 Found citation: " .. word, vim.log.levels.INFO)
                else
                  vim.notify("❌ No se encontró el archivo de bibliografía", vim.log.levels.ERROR)
                end
              end
            end, { buffer = buf, desc = "Ir a la entrada de la bibliografía" })
          end,
        })
      end

      -- Set up all enhancements
      setup_highlight_groups()
      setup_syntax_highlighting()
      setup_citation_features()

      -- Refresh highlights when colorscheme changes
      vim.api.nvim_create_autocmd("ColorScheme", {
        callback = setup_highlight_groups,
        desc = "Actualizar el resaltado de citas al cambiar de tema",
      })

    end,
  },
}
