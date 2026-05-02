return {
  -- Fix treesitter-context errors with invalid node types
  {
    "nvim-treesitter/nvim-treesitter-context",
    opts = {
      -- Disable on error instead of showing error messages
      on_attach = function(bufnr)
        -- Suppress errors from invalid node types
        local ok = pcall(function()
          vim.treesitter.get_parser(bufnr)
        end)
        return ok
      end,
    },
  },

  -- Ensure treesitter is properly configured
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      -- Suppress query errors
      query_linter = {
        enable = true,
        use_virtual_text = false,  -- Don't show inline errors
        lint_events = { "BufWrite", "CursorHold" },
      },
    },
  },
}
