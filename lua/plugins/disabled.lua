-- Centralized list of disabled plugins for better organization
return {
  -- UI plugins disabled for performance
  { "akinsho/bufferline.nvim", enabled = false },

  -- File explorer - disable neo-tree completely, we use oil.nvim
  { "nvim-neo-tree/neo-tree.nvim", enabled = false },

  -- UI - Disable noice.nvim (persistent Treesitter errors and "Property" bugs)
  -- Replaced by: cmdline.nvim + snacks.nvim (notifications + input/select)
  { "folke/noice.nvim", enabled = false },

  -- Buscar y reemplazar: se deja solo rip-substitute (<leader>sr), el más sencillo (rip.lua)
  { "MagicDuck/grug-far.nvim", enabled = false },
}
