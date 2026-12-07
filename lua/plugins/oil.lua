-- Oil.nvim: Edit your filesystem like a buffer
-- URL: https://github.com/stevearc/oil.nvim

return {
  "stevearc/oil.nvim",

  -- Load Oil immediately to ensure keymap priority
  lazy = false,
  priority = 1000, -- Highest priority plugin loading

  keys = {
    { "-", "<CMD>Oil<CR>", desc = "Open Oil (parent dir)" },
    { "<leader>e", "<CMD>Oil --float<CR>", desc = "Abrir explorador de archivos (flotante)" },
  },

  -- Also load when opening directories
  init = function()
    if vim.fn.isdirectory(vim.fn.expand("%")) == 1 then
      require("lazy").load({ plugins = { "oil.nvim" } })
    end
  end,

  opts = {
    -- ── Core behavior ────────────────────────────────────────────────────
    -- Oil will take over directory buffers (e.g. `vim .` or `:e src/`)
    default_file_explorer = true,

    -- Default columns (toggle detail view with `gd`)
    columns = {
      "icon",
      -- "permissions",
      -- "size",
      -- "mtime",
    },

    -- Buffer-local options for oil buffers
    buf_options = {
      buflisted = false,
      bufhidden = "hide",
    },

    -- Window-local options for oil buffers
    win_options = {
      wrap = false,
      signcolumn = "no",
      cursorcolumn = false,
      foldcolumn = "0",
      spell = false,
      list = false,
      conceallevel = 3,
      concealcursor = "nvic",
      number = false,
      relativenumber = false,
      cursorline = true,
    },

    -- Send deleted files to the trash for safety (recoverable)
    delete_to_trash = true,

    -- Skip the confirmation popup for simple operations
    skip_confirm_for_simple_edits = true,

    -- Selecting a new/moved/renamed file or directory will prompt to save first
    prompt_save_on_select_new_entry = false,

    -- Auto-cleanup hidden buffers (set to false to disable entirely)
    cleanup_delay_ms = 2000,

    -- Constrain cursor to editable areas
    constrain_cursor = "editable",

    -- Watch filesystem for external changes and reload oil
    watch_for_changes = true,

    -- Keep default keymaps as a base; overridden below
    use_default_keymaps = true,

    -- ── LSP integration ──────────────────────────────────────────────────
    lsp_file_methods = {
      enabled = true,
      timeout_ms = 1000,
      autosave_changes = "unmodified",
    },

    -- ── Keymaps in oil buffer ────────────────────────────────────────────
    keymaps = {
      ["g?"] = "actions.show_help",
      ["<CR>"] = "actions.select",
      ["<C-x>"] = { "actions.select", opts = { vertical = true }, desc = "Open in vertical split" },
      ["<C-v>"] = { "actions.select", opts = { horizontal = true }, desc = "Open in horizontal split" },
      ["<C-t>"] = { "actions.select", opts = { tab = true }, desc = "Open in new tab" },

      -- Preview window: toggle + scroll
      ["<C-p>"] = { "actions.preview", desc = "Toggle file preview" },
      ["<M-j>"] = { "actions.preview_scroll_down", desc = "Scroll preview down" },
      ["<M-k>"] = { "actions.preview_scroll_up", desc = "Scroll preview up" },
      ["<M-h>"] = { "actions.preview_scroll_left", desc = "Scroll preview left" },
      ["<M-l>"] = { "actions.preview_scroll_right", desc = "Scroll preview right" },

      ["<C-c>"] = "actions.close",
      ["<C-r>"] = "actions.refresh",
      ["-"] = "actions.parent",
      ["_"] = "actions.open_cwd",
      ["`"] = "actions.cd",
      ["~"] = { "actions.cd", opts = { scope = "tab" }, desc = ":tcd to the current oil directory" },
      ["gs"] = "actions.change_sort",
      ["gx"] = "actions.open_external",
      ["g."] = "actions.toggle_hidden",
      ["g\\"] = "actions.toggle_trash",

      -- Toggle detail view (icon-only ↔ icon+permissions+size+mtime)
      ["gd"] = {
        desc = "Toggle detail view",
        callback = function()
          local detail = vim.b.oil_detail
          vim.b.oil_detail = not detail
          require("oil").set_columns(vim.b.oil_detail and { "icon", "permissions", "size", "mtime" } or { "icon" })
        end,
      },

      -- Quick quit
      ["q"] = "actions.close",

      -- Open built-in terminal at current oil directory
      ["gt"] = { "actions.open_terminal", desc = "Open terminal in oil directory" },

      -- Send entries to quickfix / loclist
      ["gq"] = { "actions.send_to_qflist", desc = "Send entries to quickfix list" },
      ["gQ"] = { "actions.add_to_qflist", desc = "Add entries to quickfix list" },
      ["gw"] = { "actions.send_to_loclist", desc = "Send entries to location list" },
      ["gW"] = { "actions.add_to_loclist", desc = "Add entries to location list" },

      -- System clipboard integration (cross-application file copy/paste)
      ["<leader>oy"] = { "actions.copy_to_system_clipboard", desc = "Copy entries to system clipboard" },
      ["<leader>op"] = { "actions.paste_from_system_clipboard", desc = "Paste entries from system clipboard" },

      -- Open the cmdline pre-populated with the current entry
      [":"] = { "actions.open_cmdline", desc = "Open cmdline with entry" },
      ["<leader>oc"] = { "actions.open_cmdline_dir", desc = "Open cmdline at oil directory" },

      -- Yank entry filename into default register
      ["yy"] = { "actions.yank_entry", desc = "Yank entry path to register" },

      -- Enhanced save / save-and-close for file operations
      ["<C-s>"] = {
        desc = "Save oil changes immediately",
        callback = function()
          require("oil").save({ confirm = false })
          vim.notify("💾 Oil: Changes saved", vim.log.levels.INFO)
        end,
      },
      ["<leader>wo"] = {
        desc = "Save changes and close oil",
        callback = function()
          require("oil").save({ confirm = false }, function()
            vim.cmd("bdelete!")
            vim.notify("💾 Oil: File operations saved and closed", vim.log.levels.INFO)
          end)
        end,
      },

      -- ── Copy file paths ──────────────────────────────────────────────
      ["gy"] = {
        desc = "Copy absolute path to clipboard",
        callback = function()
          local oil = require("oil")
          local entry = oil.get_cursor_entry()
          local dir = oil.get_current_dir()
          if not entry or not dir then
            vim.notify("Oil: no entry/dir to copy", vim.log.levels.WARN)
            return
          end
          local abs = vim.fn.fnamemodify(dir .. entry.name, ":p")
          vim.fn.setreg("+", abs)
          vim.notify("Copied path: " .. abs)
        end,
      },
      ["gY"] = {
        desc = "Copy relative path to clipboard",
        callback = function()
          local oil = require("oil")
          local entry = oil.get_cursor_entry()
          local dir = oil.get_current_dir()
          if not entry or not dir then
            vim.notify("Oil: no entry/dir to copy", vim.log.levels.WARN)
            return
          end
          local abs = vim.fn.fnamemodify(dir .. entry.name, ":p")
          local rel = vim.fn.fnamemodify(abs, ":.")
          vim.fn.setreg("+", rel)
          vim.notify("Copied relative path: " .. rel)
        end,
      },
      ["gN"] = {
        desc = "Copy filename to clipboard",
        callback = function()
          local oil = require("oil")
          local entry = oil.get_cursor_entry()
          if not entry then
            vim.notify("Oil: no entry to copy", vim.log.levels.WARN)
            return
          end
          vim.fn.setreg("+", entry.name)
          vim.notify("Copied name: " .. entry.name)
        end,
      },
    },

    -- ── View options ────────────────────────────────────────────────────
    view_options = {
      -- Files starting with "." are hidden by default; toggle with `g.`
      show_hidden = false,
      is_hidden_file = function(name, bufnr)
        return vim.startswith(name, ".")
      end,
      -- Always hide noisy entries even when show_hidden is on
      is_always_hidden = function(name, bufnr)
        local always_hide = { ".DS_Store", "Thumbs.db", "__pycache__", ".mypy_cache", ".pytest_cache" }
        for _, n in ipairs(always_hide) do
          if name == n then
            return true
          end
        end
        return false
      end,
      -- "fast" disables natural ordering for very large directories
      natural_order = "fast",
      case_insensitive = false,
      sort = {
        { "type", "asc" },
        { "name", "asc" },
      },
      -- Highlight orphan symlinks distinctly
      highlight_filename = function(entry, is_hidden, is_link_target, is_link_orphan)
        if is_link_orphan then
          return "DiagnosticError"
        end
        if is_hidden then
          return "Comment"
        end
        return nil
      end,
    },

    -- ── Remote (SCP/S3) extra args ──────────────────────────────────────
    extra_scp_args = {},
    extra_s3_args = {},

    -- ── Git integration (experimental) ──────────────────────────────────
    git = {
      -- Auto `git add` newly created files? No — let user decide explicitly
      add = function(_)
        return false
      end,
      -- Auto `git mv` on rename/move (preserves history)
      mv = function(_, _)
        return true
      end,
      -- Auto `git rm` on delete? No — keeps changes reviewable in git status
      rm = function(_)
        return false
      end,
    },

    -- ── Floating Oil window (`:Oil --float`) ────────────────────────────
    float = {
      padding = 4,
      max_width = 0.9,
      max_height = 0.9,
      border = "rounded",
      win_options = {
        winblend = 0,
      },
      get_win_title = function(winid)
        local bufnr = vim.api.nvim_win_get_buf(winid)
        local dir = require("oil").get_current_dir(bufnr)
        if dir then
          return " 📁 " .. vim.fn.fnamemodify(dir, ":~") .. " "
        end
        return " 📁 oil "
      end,
      preview_split = "right",
      override = function(conf)
        return conf
      end,
    },

    -- ── File preview window ─────────────────────────────────────────────
    preview_win = {
      -- Auto-update preview as the cursor moves through the listing
      update_on_cursor_moved = true,
      -- "fast_scratch" avoids attaching LSP and only loads visible portion
      preview_method = "fast_scratch",
      -- Skip preview for binaries and very large files to keep navigation snappy
      disable_preview = function(filename)
        local size = vim.fn.getfsize(filename)
        if size < 0 or size > 5 * 1024 * 1024 then
          return true
        end
        local skip_ext = {
          exe = true,
          dll = true,
          so = true,
          dylib = true,
          bin = true,
          o = true,
          a = true,
          obj = true,
          class = true,
          iso = true,
          img = true,
          dmg = true,
          tar = true,
          gz = true,
          bz2 = true,
          xz = true,
          zip = true,
          rar = true,
          ["7z"] = true,
          mp4 = true,
          mkv = true,
          mov = true,
          avi = true,
          webm = true,
          flv = true,
          mp3 = true,
          flac = true,
          ogg = true,
          wav = true,
          m4a = true,
          jpg = true,
          jpeg = true,
          png = true,
          gif = true,
          bmp = true,
          webp = true,
          ico = true,
          pdf = true,
          doc = true,
          docx = true,
          xls = true,
          xlsx = true,
          ppt = true,
          pptx = true,
        }
        local ext = vim.fn.fnamemodify(filename, ":e"):lower()
        return skip_ext[ext] == true
      end,
      win_options = {
        wrap = false,
        number = true,
        relativenumber = false,
        signcolumn = "no",
        cursorline = false,
        foldcolumn = "0",
      },
    },

    -- ── Floating action confirmation window ─────────────────────────────
    confirmation = {
      max_width = 0.9,
      min_width = { 40, 0.4 },
      width = nil,
      max_height = 0.9,
      min_height = { 5, 0.1 },
      height = nil,
      border = "rounded",
      win_options = {
        winblend = 0,
      },
    },

    -- ── Floating progress window ────────────────────────────────────────
    progress = {
      max_width = 0.9,
      min_width = { 40, 0.4 },
      width = nil,
      max_height = { 10, 0.9 },
      min_height = { 5, 0.1 },
      height = nil,
      border = "rounded",
      minimized_border = "none",
      win_options = {
        winblend = 0,
      },
    },

    -- ── Floating SSH window ─────────────────────────────────────────────
    ssh = {
      border = "rounded",
    },

    -- ── Floating keymaps help window ────────────────────────────────────
    keymaps_help = {
      border = "rounded",
    },
  },

  dependencies = {
    "nvim-tree/nvim-web-devicons",
  },

  config = function(_, opts)
    require("oil").setup(opts)

    -- Custom autocmds for Oil
    vim.api.nvim_create_autocmd("FileType", {
      pattern = "oil",
      callback = function(args)
        -- Set local options for oil buffers
        vim.opt_local.colorcolumn = ""
        vim.opt_local.signcolumn = "no"

        -- Auto-open preview window when entering an oil buffer.
        -- Defer so the buffer is fully populated before triggering preview.
        vim.defer_fn(function()
          if not vim.api.nvim_buf_is_valid(args.buf) then
            return
          end
          if vim.bo[args.buf].filetype ~= "oil" then
            return
          end
          if vim.b[args.buf].oil_preview_opened then
            return
          end
          local ok = pcall(function()
            require("oil.actions").preview.callback()
          end)
          if ok then
            vim.b[args.buf].oil_preview_opened = true
          end
        end, 80)

        -- Enhanced auto-save when leaving oil buffer with changes
        vim.api.nvim_create_autocmd("BufLeave", {
          buffer = 0,
          callback = function()
            if vim.bo.modified then
              local ok, err = pcall(function()
                require("oil").save({ confirm = false }, function()
                  vim.notify("💾 Oil: Auto-saved changes on buffer leave", vim.log.levels.INFO)
                  -- Restart Marksman LSP after file operations to refresh file references
                  vim.defer_fn(function()
                    local clients = vim.lsp.get_clients({ name = "marksman" })
                    for _, client in ipairs(clients) do
                      if client and client.is_stopped() == false then
                        vim.notify("🔄 Restarting Marksman LSP after file operations", vim.log.levels.INFO)
                        client.stop()
                        vim.defer_fn(function()
                          vim.cmd("LspStart marksman")
                        end, 1000)
                        break
                      end
                    end
                  end, 500)
                end)
              end)
              if not ok then
                vim.notify("Oil: Auto-save failed - " .. (err or "unknown error"), vim.log.levels.ERROR)
                pcall(function()
                  vim.cmd("silent! write")
                end)
              end
            end
          end,
        })
      end,
    })

    -- Global keymap to open Oil in current buffer's directory
    vim.keymap.set("n", "<leader>-", function()
      local oil = require("oil")
      local current_buf = vim.api.nvim_get_current_buf()
      local current_file = vim.api.nvim_buf_get_name(current_buf)

      if current_file and current_file ~= "" then
        local dir = vim.fn.fnamemodify(current_file, ":h")
        oil.open(dir)
      else
        oil.open()
      end
    end, { desc = "Open Oil in current file's directory" })
  end,
}
