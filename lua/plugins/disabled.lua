-- Centralized list of disabled plugins for better organization
return {
  -- UI plugins disabled for performance
  { "akinsho/bufferline.nvim", enabled = false },

  -- Git plugins - using custom keymaps instead
  { "dinhhuy258/git.nvim", enabled = true },
  { "lewis6991/gitsigns.nvim", enabled = true },

  -- AI tools - OpenCode.nvim como principal, otros opcionales
  { "CopilotC-Nvim/CopilotChat.nvim", enabled = true },
  { "greggh/claude-code.nvim", enabled = false },

  -- File explorer - disable neo-tree completely, we use oil.nvim
  { "nvim-neo-tree/neo-tree.nvim", enabled = false },

  -- UI - Disable noice.nvim (persistent Treesitter errors and "Property" bugs)
  -- Replaced by: cmdline.nvim + snacks.nvim (notifications + input/select)
  { "folke/noice.nvim", enabled = false },
}
