-- Zoxide Integration - Minimal setup (search functionality handled by fzf-lua)
return {
  {
    "nanotee/zoxide.vim",
    config = function()
      -- Basic zoxide commands without fzf integration (handled by fzf-lua)
      vim.api.nvim_create_user_command("Zoxide", function(opts)
        local cmd = opts.args
        if cmd == "" then
          vim.cmd("Z")
        else
          vim.cmd("Z " .. cmd)
        end
      end, {
        nargs = "?",
        desc = "Zoxide navigation",
      })

      -- Auto-update zoxide when changing directories in Neovim
      vim.api.nvim_create_autocmd("DirChanged", {
        pattern = "*",
        callback = function()
          local cwd = vim.fn.getcwd()
          -- Add current directory to zoxide database
          vim.fn.system("zoxide add " .. vim.fn.shellescape(cwd))
        end,
      })
    end,
  },
}