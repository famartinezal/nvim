local python_path = vim.fn.exepath("python3") or vim.fn.exepath("python") or "/usr/bin/python3"

return {
  {
    "linux-cultist/venv-selector.nvim",
    enabled = false,
  },

  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      opts = opts or {}
      opts.ensure_installed = opts.ensure_installed or {}
      local wanted = { "python", "markdown", "markdown_inline", "yaml" }
      for _, lang in ipairs(wanted) do
        if not vim.tbl_contains(opts.ensure_installed, lang) then
          table.insert(opts.ensure_installed, lang)
        end
      end
      return opts
    end,
  },

  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      opts = opts or {}
      opts.mason = opts.mason or { ensure_installed = {} }
      opts.servers = vim.tbl_deep_extend("force", opts.servers or {}, {
        ruff = {
          on_attach = function(client, bufnr)
            if client and client.server_capabilities then
              client.server_capabilities.hoverProvider = false
            end
          end,
          init_options = { settings = { logLevel = "error" } },
          cmd_env = { RUFF_TRACE = "messages" },
        },
        pyright = {
          offset_encoding = "utf-8",
          handlers = {
            ["textDocument/publishDiagnostics"] = function() end,
          },
          settings = {
            python = {
              pythonPath = python_path,
              analysis = {
                typeCheckingMode = "off",
                diagnosticMode = "off",
              },
            },
          },
        },
      })
      return opts
    end,
  },

  {
    "mfussenegger/nvim-dap-python",
    ft = "python",
    build = false,
    config = function()
      require("dap-python").setup(python_path)
    end,
    keys = {
      {
        "<leader>dPt",
        function()
          require("dap-python").test_method()
        end,
        desc = "Debug Method",
      },
      {
        "<leader>dPc",
        function()
          require("dap-python").test_class()
        end,
        desc = "Debug Class",
      },
    },
  },
}
