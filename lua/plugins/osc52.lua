-- OSC52 clipboard for remote yanks
-- Only auto-copies on SSH/remote sessions to avoid disrupting local registers

return {
  {
    "ojroques/nvim-osc52",
    lazy = false,
    cond = function()
      -- Enable when editing over SSH (remote host), or inside tmux on a remote
      -- Detect SSH via common env vars set on the remote machine
      return vim.env.SSH_CONNECTION ~= nil or vim.env.SSH_TTY ~= nil
    end,
    opts = {
      -- No length limit; many servers cap ~100k chars anyway
      max_length = 0,
      silent = true,
      trim = false,
    },
    config = function(_, opts)
      local ok, osc52 = pcall(require, "osc52")
      if not ok then return end
      osc52.setup(opts)

      -- Auto-copy yanks from the default register with OSC52 (remote → local)
      vim.api.nvim_create_autocmd("TextYankPost", {
        desc = "Copiar lo copiado al portapapeles del sistema por OSC52 en equipos remotos",
        callback = function()
          if vim.v.event.operator == 'y' and (vim.v.event.regname == '' or vim.v.event.regname == '"') then
            pcall(osc52.copy_register, '"')
          end
        end,
      })
    end,
  },
}

