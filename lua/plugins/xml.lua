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
              -- XML catalog support for schema validation
              catalogs = {
                "/etc/xml/catalog",
                "~/.config/xml/catalog.xml",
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
              -- Code lens settings
              codeLens = {
                enabled = true,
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

          -- XML-specific options
          vim.opt_local.foldmethod = "syntax"
          vim.opt_local.foldlevelstart = 1

          -- Enable syntax highlighting for embedded content
          vim.g.xml_syntax_folding = 1
        end,
      })
    end,
  },

  -- XML formatting is now handled by the centralized formatting.lua plugin

  -- Enhanced XML tree-sitter support
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = {
        "xml",
        "dtd",
        "html", -- Often used with XML
      },
      highlight = {
        enable = true,
        additional_vim_regex_highlighting = { "xml" },
      },
      indent = {
        enable = true,
      },
      -- XML-specific text objects
      textobjects = {
        select = {
          enable = true,
          lookahead = true,
          keymaps = {
            ["at"] = "@tag.outer",
            ["it"] = "@tag.inner",
            ["aa"] = "@attribute.outer",
            ["ia"] = "@attribute.inner",
          },
        },
        move = {
          enable = true,
          set_jumps = true,
          goto_next_start = {
            ["]t"] = "@tag.outer",
            ["]a"] = "@attribute.outer",
          },
          goto_next_end = {
            ["]T"] = "@tag.outer",
            ["]A"] = "@attribute.outer",
          },
          goto_previous_start = {
            ["[t"] = "@tag.outer",
            ["[a"] = "@attribute.outer",
          },
          goto_previous_end = {
            ["[T"] = "@tag.outer",
            ["[A"] = "@attribute.outer",
          },
        },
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

  -- Better XML folding
  {
    "tmhedberg/SimpylFold",
    ft = { "xml", "xsd", "xsl", "xslt" },
    config = function()
      vim.g.SimpylFold_docstring_preview = 1
      vim.g.SimpylFold_fold_docstring = 0
    end,
  },

  -- XML-specific keymaps and commands
  {
    "folke/which-key.nvim",
    ft = { "xml", "xsd", "xsl", "xslt", "wsdl" },
    config = function()
      local wk = require("which-key")
      wk.add({
        { "<leader>X", group = "XML Tools", mode = "n" },
        { "<leader>Xf", "<cmd>lua vim.lsp.buf.format()<cr>", desc = "Format XML", mode = "n" },
        { "<leader>Xv", "<cmd>lua vim.lsp.buf.code_action()<cr>", desc = "XML Validation", mode = "n" },
        { "<leader>Xt", "<cmd>XMLTidy<cr>", desc = "Tidy XML", mode = "n" },
        { "<leader>Xm", "<cmd>XMLMinify<cr>", desc = "Minify XML", mode = "n" },
        { "<leader>Xp", "<cmd>XMLPretty<cr>", desc = "Pretty Print XML", mode = "n" },
        { "<leader>Xs", "<cmd>XMLStructure<cr>", desc = "Show XML Structure", mode = "n" },
        { "<leader>XV", "<cmd>XMLValidate<cr>", desc = "Validate XML File", mode = "n" },
      })
    end,
  },

  -- Custom XML commands and utilities
  {
    "vim-scripts/xml.vim",
    ft = { "xml", "xsd", "xsl", "xslt", "wsdl" },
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
      end, { desc = "Pretty print XML with UTF-8 encoding" })

      vim.api.nvim_create_user_command("XMLValidate", function()
        local file = vim.fn.expand("%:p")
        local result = vim.fn.system("xmllint --noout " .. vim.fn.shellescape(file))
        if vim.v.shell_error == 0 then
          vim.notify("XML is valid", vim.log.levels.INFO)
        else
          vim.notify("XML validation failed:\n" .. result, vim.log.levels.ERROR)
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
          vim.notify("XML Structure:\n" .. table.concat(structure, "\n"), vim.log.levels.INFO)
        else
          vim.notify("No XML tags found", vim.log.levels.WARN)
        end
      end, { desc = "Show XML document structure" })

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

