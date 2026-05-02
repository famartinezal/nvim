return {
  -- Julia language support - COMPLETELY DISABLED to prevent LaTeX errors
  {
    "JuliaEditorSupport/julia-vim",
    enabled = false, -- This plugin causes LaTeXtoUnicode errors
  },

  -- Custom Julia configuration - using init.lua approach
  {
    dir = vim.fn.stdpath("config"),
    name = "julia-custom-config",
    event = "FileType julia",
    init = function()
      -- Julia-specific keymaps only in Julia files
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "julia",
        callback = function()
          local buf = vim.api.nvim_get_current_buf()
          
          -- REPL integration
          vim.keymap.set("n", "<leader>ju", function()
            vim.cmd("terminal julia")
          end, { desc = "Julia: Start REPL", buffer = buf })
          
          vim.keymap.set("v", "<leader>js", function()
            vim.cmd("'<,'>w !julia")
          end, { desc = "Julia: Send selection", buffer = buf })
          
          vim.keymap.set("n", "<leader>jf", function()
            vim.cmd("%w !julia")
          end, { desc = "Julia: Run file", buffer = buf })
          
          -- Unicode helpers (common Julia symbols)
          local unicode_maps = {
            ["<leader>ua"] = "α",  -- alpha
            ["<leader>ub"] = "β",  -- beta  
            ["<leader>ug"] = "γ",  -- gamma
            ["<leader>ud"] = "δ",  -- delta
            ["<leader>ue"] = "ε",  -- epsilon
            ["<leader>ul"] = "λ",  -- lambda
            ["<leader>um"] = "μ",  -- mu
            ["<leader>up"] = "π",  -- pi
            ["<leader>us"] = "σ",  -- sigma
            ["<leader>uw"] = "ω",  -- omega
            ["<leader>uD"] = "Δ",  -- Delta
            ["<leader>uL"] = "Λ",  -- Lambda
            ["<leader>uP"] = "Π",  -- Pi
            ["<leader>uS"] = "Σ",  -- Sigma
            ["<leader>uinf"] = "∞", -- infinity
            ["<leader>usum"] = "∑", -- sum
            ["<leader>uint"] = "∫", -- integral
          }
          
          for key, symbol in pairs(unicode_maps) do
            vim.keymap.set("i", key, symbol, { 
              desc = "Insert " .. symbol, 
              buffer = buf 
            })
          end
        end,
      })
    end,
  },

  -- Julia LSP support
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        julials = {
          offset_encoding = "utf-8",
          settings = {
            julia = {
              symbolCacheDownload = true,
              enableTelemetry = false,
            },
          },
        },
      },
    },
  },

  -- Treesitter support for Julia
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      if type(opts.ensure_installed) == "table" then
        vim.list_extend(opts.ensure_installed, { "julia" })
      end
    end,
  },

  -- Mason configuration moved to mason.lua
}