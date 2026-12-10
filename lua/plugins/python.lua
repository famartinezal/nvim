-- El Python se busca al cargar cada plugin, no al arrancar (rutas.python() lo recuerda).
-- Los analizadores python, markdown y yaml ya los instala LazyVim.
return {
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
              pythonPath = require("config.rutas").python(),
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
    -- Se carga junto con nvim-dap (al pulsar una tecla de depuración), no con cada archivo
    -- de Python: las copias ocultas de otter en un .qmd también son "python" (unos 95 ms).
    lazy = true,
    build = false,
    config = function()
      require("dap-python").setup(require("config.rutas").python())
      -- Se depura con el entorno del proyecto, o con el que se eligió con F9
      require("dap-python").resolve_python = function()
        return require("config.entornos").python_de()
      end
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
