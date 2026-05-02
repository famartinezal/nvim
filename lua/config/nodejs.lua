-- Simplified Node.js setup
local M = {}

function M.setup()
  local host = vim.fn.exepath("neovim-node-host")

  if host ~= "" then
    vim.g.node_host_prog = host
  else
    vim.g.node_host_prog = nil
  end
end

return M
