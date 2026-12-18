-- XML Configuration for Neovim
-- Comprehensive XML support with language server, formatting, and specialized tools

return {
  -- XML Language Server Support
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- XML Language Server - provides IntelliSense, validation, and more
        lemminx = {
          settings = {
            xml = {
              -- Enable XML validation
              validation = {
                enabled = true,
                namespaces = {
                  enabled = "always",
                },
              },
              -- Format settings
              format = {
                enabled = true,
                spaceBeforeEmptyCloseTag = true,
                joinCDATALines = false,
                joinContentLines = false,
                joinCommentLines = false,
                formatComments = true,
                preserveEmptyContent = false,
                preserveAttributeLineBreaks = false,
              },
              -- Completion settings
              completion = {
                autoCloseTags = true,
                autoCloseRemovesContent = false,
              },
              codeLens = {
                enabled = false,
              },
              -- Hover settings
              hover = {
                enabled = true,
              },
              -- Symbol settings
              symbols = {
                enabled = true,
                excluded = {},
                maxItemsComputed = 5000,
                showReferencedGrammars = true,
              },
            },
          },
        },
      },
    },
  },

  -- XML-specific plugins
  {
    -- Enhanced XML editing with text objects and navigation
    "amadeus/vim-xml",
    ft = { "xml", "xsd", "xsl", "xslt", "wsdl", "pom", "config" },
    config = function()
      -- XML-specific settings
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "xml", "xsd", "xsl", "xslt", "wsdl" },
        callback = function()
          -- Indentation settings for XML
          vim.opt_local.shiftwidth = 2
          vim.opt_local.tabstop = 2
          vim.opt_local.expandtab = true
          vim.opt_local.autoindent = true
          vim.opt_local.smartindent = true
          -- El plegado lo hace treesitter (foldexpr de LazyVim). Antes era "syntax", que no
          -- plegaba nada: con treesitter activo el búfer no tiene 'syntax' (2026-12-18).

          -- Atajos XML solo en este búfer (antes eran un `config` de which-key que
          -- reemplazaba la configuración de which-key de LazyVim).
          local map = function(lhs, rhs, desc)
            vim.keymap.set("n", lhs, rhs, { buffer = true, desc = desc })
          end
          require("which-key").add({ { "<leader>X", group = "XML Tools", buffer = 0 } })
          map("<leader>Xf", function() vim.lsp.buf.format() end, "Format XML")
          map("<leader>Xv", function() vim.lsp.buf.code_action() end, "XML Validation")
          map("<leader>Xt", "<cmd>XMLTidy<cr>", "Tidy XML")
          map("<leader>Xm", "<cmd>XMLMinify<cr>", "Minify XML")
          map("<leader>Xp", "<cmd>XMLPretty<cr>", "Pretty Print XML")
          map("<leader>Xs", "<cmd>XMLStructure<cr>", "Show XML Structure")
          map("<leader>XV", "<cmd>XMLValidate<cr>", "Validate XML File")
        end,
      })
    end,
  },

  -- XML formatting is now handled by the centralized formatting.lua plugin

  -- Enhanced XML tree-sitter support
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      -- Resaltado y sangría los activa LazyVim para cada tipo de archivo
      ensure_installed = {
        "xml",
        "dtd",
        "html", -- Often used with XML
      },
    },
  },

  -- XML tag matching and manipulation
  {
    "gregsexton/MatchTag",
    ft = { "xml", "html", "xhtml", "xsd", "xsl", "xslt" },
    config = function()
      vim.g.MatchTagAlwaysOn = 1
    end,
  },

  -- Comandos propios de XML. Antes colgaban de "vim-scripts/xml.vim", que se quitó
  -- (2026-12-18): ponía más de 30 atajos con <LocalLeader> (\) y convertía «;;» en una
  -- etiqueta mientras se escribía; cerrar etiquetas ya lo hace nvim-ts-autotag de LazyVim.
  {
    "amadeus/vim-xml",
    init = function()
      -- Create custom XML commands
      vim.api.nvim_create_user_command("XMLTidy", function()
        vim.cmd("%!xmllint --format -")
      end, { desc = "Tidy XML using xmllint" })

      vim.api.nvim_create_user_command("XMLMinify", function()
        vim.cmd("%!xmllint --noblanks -")
      end, { desc = "Minify XML using xmllint" })

      vim.api.nvim_create_user_command("XMLPretty", function()
        vim.cmd("%!xmllint --format --encode UTF-8 -")
      end, { desc = "Formatear el XML (UTF-8)" })

      vim.api.nvim_create_user_command("XMLValidate", function()
        local file = vim.fn.expand("%:p")
        local result = vim.fn.system("xmllint --noout " .. vim.fn.shellescape(file))
        if vim.v.shell_error == 0 then
          vim.notify("El XML es válido", vim.log.levels.INFO)
        else
          vim.notify("El XML no es válido:\n" .. result, vim.log.levels.ERROR)
        end
      end, { desc = "Validate XML using xmllint" })

      vim.api.nvim_create_user_command("XMLStructure", function()
        local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
        local content = table.concat(lines, "\n")
        local structure = {}

        -- Simple XML structure parser
        for tag in content:gmatch("<([^/][^>]*)>") do
          local tagname = tag:match("^(%S+)")
          if tagname and not tagname:match("^%?") and not tagname:match("^!") then
            table.insert(structure, tagname)
          end
        end

        if #structure > 0 then
          vim.notify("Estructura del XML:\n" .. table.concat(structure, "\n"), vim.log.levels.INFO)
        else
          vim.notify("No se encontraron etiquetas XML", vim.log.levels.WARN)
        end
      end, { desc = "Ver la estructura del documento XML" })

      -- XML-specific abbreviations
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "xml", "xsd", "xsl", "xslt" },
        callback = function()
          -- Common XML abbreviations
          vim.cmd('iabbrev xmlversion <?xml version="1.0" encoding="UTF-8"?>')
          vim.cmd("iabbrev xmldtd <!DOCTYPE>")
          vim.cmd("iabbrev cdata <![CDATA[]]>")
          vim.cmd("iabbrev xmlcomment <!-- -->")
        end,
      })
    end,
  },
}

