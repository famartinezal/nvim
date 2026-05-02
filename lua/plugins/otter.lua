return {
  {
    "jmbuhr/otter.nvim",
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

