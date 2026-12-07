return {
  {
    "jmbuhr/otter.nvim",
    -- Load LSP filetype handlers before Otter creates embedded-language buffers.
    dependencies = { "neovim/nvim-lspconfig" },
    opts = {
      lsp = {
        hover = {
          border = "rounded",
        },
      },
      buffers = {
        set_filetype = true,
        write_to_disk = false,
      },
      strip_wrapping_quote_characters = { "'", '"', "`" },
      handle_leading_whitespace = true,
      verbose = {
        no_execute = false,
      },
    },
  },
}

