-- Oil.nvim: Edit your filesystem like a buffer
-- URL: https://github.com/stevearc/oil.nvim

return {
  "stevearc/oil.nvim",

  -- Load Oil immediately to ensure keymap priority
  lazy = false,
  priority = 1000, -- Highest priority plugin loading

  keys = {
    { "-", "<CMD>Oil<CR>", desc = "Abrir la carpeta superior (Oil)" },
    { "<leader>e", "<CMD>Oil --float<CR>", desc = "Abrir explorador de archivos (flotante)" },
  },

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
      ["<C-x>"] = { "actions.select", opts = { vertical = true }, desc = "Abrir en división vertical" },
      ["<C-v>"] = { "actions.select", opts = { horizontal = true }, desc = "Abrir en división horizontal" },
      ["<C-t>"] = { "actions.select", opts = { tab = true }, desc = "Abrir en una pestaña nueva" },

      -- Preview window: toggle + scroll
      ["<C-p>"] = { "actions.preview", desc = "Mostrar u ocultar la vista previa" },
      ["<M-j>"] = { "actions.preview_scroll_down", desc = "Desplazar la vista previa hacia abajo" },
      ["<M-k>"] = { "actions.preview_scroll_up", desc = "Desplazar la vista previa hacia arriba" },
      ["<M-h>"] = { "actions.preview_scroll_left", desc = "Desplazar la vista previa a la izquierda" },
      ["<M-l>"] = { "actions.preview_scroll_right", desc = "Desplazar la vista previa a la derecha" },

      ["<C-c>"] = "actions.close",
      ["<C-r>"] = "actions.refresh",
      ["-"] = "actions.parent",
      ["_"] = "actions.open_cwd",
      ["`"] = "actions.cd",
      ["~"] = { "actions.cd", opts = { scope = "tab" }, desc = "Usar esta carpeta como carpeta de trabajo de la pestaña" },
      ["gs"] = "actions.change_sort",
      ["gx"] = "actions.open_external",
      ["g."] = "actions.toggle_hidden",
      ["g\\"] = "actions.toggle_trash",

      -- Toggle detail view (icon-only ↔ icon+permissions+size+mtime)
      ["gd"] = {
        desc = "Mostrar u ocultar los detalles",
        callback = function()
          local detail = vim.b.oil_detail
          vim.b.oil_detail = not detail
          require("oil").set_columns(vim.b.oil_detail and { "icon", "permissions", "size", "mtime" } or { "icon" })
        end,
      },

      -- Quick quit
      ["q"] = "actions.close",

      -- Open built-in terminal at current oil directory
      ["gt"] = { "actions.open_terminal", desc = "Abrir una terminal en esta carpeta" },

      -- Send entries to quickfix / loclist
      ["gq"] = { "actions.send_to_qflist", desc = "Enviar entradas a Quickfix" },
      ["gQ"] = { "actions.add_to_qflist", desc = "Agregar entradas a Quickfix" },
      ["gw"] = { "actions.send_to_loclist", desc = "Enviar entradas a la lista de ubicaciones" },
      ["gW"] = { "actions.add_to_loclist", desc = "Agregar entradas a la lista de ubicaciones" },

      -- System clipboard integration (cross-application file copy/paste)
      ["<leader>oy"] = { "actions.copy_to_system_clipboard", desc = "Copiar entradas al portapapeles" },
      ["<leader>op"] = { "actions.paste_from_system_clipboard", desc = "Pegar entradas del portapapeles" },

      -- Open the cmdline pre-populated with the current entry
      [":"] = { "actions.open_cmdline", desc = "Línea de comandos con la entrada" },
      ["<leader>oc"] = { "actions.open_cmdline_dir", desc = "Línea de comandos en esta carpeta" },

      -- Yank entry filename into default register
      ["yy"] = { "actions.yank_entry", desc = "Copiar la ruta de la entrada" },

      -- Enhanced save / save-and-close for file operations
      ["<C-s>"] = {
        desc = "Guardar los cambios de Oil",
        callback = function()
          require("oil").save({ confirm = false })
          vim.notify("💾 Oil: cambios guardados", vim.log.levels.INFO)
        end,
      },
      ["<leader>wo"] = {
        desc = "Guardar los cambios y cerrar Oil",
        callback = function()
          require("oil").save({ confirm = false }, function()
            vim.cmd("bdelete!")
            vim.notify("💾 Oil: cambios guardados y cerrado", vim.log.levels.INFO)
          end)
        end,
      },

      -- ── Copy file paths ──────────────────────────────────────────────
      ["gy"] = {
        desc = "Copiar la ruta completa al portapapeles",
        callback = function()
          local oil = require("oil")
          local entry = oil.get_cursor_entry()
          local dir = oil.get_current_dir()
          if not entry or not dir then
            vim.notify("Oil: no hay entrada ni carpeta para copiar", vim.log.levels.WARN)
            return
          end
          local abs = vim.fn.fnamemodify(dir .. entry.name, ":p")
          vim.fn.setreg("+", abs)
          vim.notify("Ruta copiada: " .. abs)
        end,
      },
      ["gY"] = {
        desc = "Copiar la ruta relativa al portapapeles",
        callback = function()
          local oil = require("oil")
          local entry = oil.get_cursor_entry()
          local dir = oil.get_current_dir()
          if not entry or not dir then
            vim.notify("Oil: no hay entrada ni carpeta para copiar", vim.log.levels.WARN)
            return
          end
          local abs = vim.fn.fnamemodify(dir .. entry.name, ":p")
          local rel = vim.fn.fnamemodify(abs, ":.")
          vim.fn.setreg("+", rel)
          vim.notify("Ruta relativa copiada: " .. rel)
        end,
      },
      ["gN"] = {
        desc = "Copiar el nombre al portapapeles",
        callback = function()
          local oil = require("oil")
          local entry = oil.get_cursor_entry()
          if not entry then
            vim.notify("Oil: no hay entrada para copiar", vim.log.levels.WARN)
            return
          end
          vim.fn.setreg("+", entry.name)
          vim.notify("Nombre copiado: " .. entry.name)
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

        -- Vista previa automática al abrir oil. Espera a que oil termine de listar la carpeta
        -- (evento OilEnter): con un plazo fijo de 80 ms, en carpetas lentas (OneDrive) aún no
        -- había entradas y salía «Could not find entry under cursor». En carpetas vacías no se abre.
        -- Solo en la ventana donde abriste oil: si la entrada es una carpeta, la vista previa
        -- es otro búfer oil, y abrirle vista previa a ella encadenaba ventanas sin fin.
        local function abrir_vista_previa()
          local buf = args.buf
          if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].filetype ~= "oil" or vim.b[buf].oil_preview_opened then
            return
          end
          if vim.api.nvim_get_current_buf() ~= buf or vim.wo.previewwindow then
            return
          end
          if not require("oil").get_cursor_entry() then
            return
          end
          if pcall(require("oil.actions").preview.callback) then
            vim.b[buf].oil_preview_opened = true
          end
        end
        if vim.b[args.buf].oil_ready then
          vim.schedule(abrir_vista_previa)
        else
          vim.api.nvim_create_autocmd("User", {
            pattern = "OilEnter",
            callback = function(ev)
              if ev.data and ev.data.buf == args.buf then
                vim.schedule(abrir_vista_previa)
                return true
              end
            end,
          })
        end

        -- Enhanced auto-save when leaving oil buffer with changes
        vim.api.nvim_create_autocmd("BufLeave", {
          buffer = 0,
          callback = function()
            if vim.bo.modified then
              local ok, err = pcall(function()
                require("oil").save({ confirm = false }, function()
                  vim.notify("💾 Oil: cambios guardados al salir", vim.log.levels.INFO)
                  -- Restart Marksman LSP after file operations to refresh file references
                  vim.defer_fn(function()
                    local clients = vim.lsp.get_clients({ name = "marksman" })
                    for _, client in ipairs(clients) do
                      if client and client.is_stopped() == false then
                        vim.notify("🔄 Reiniciando Marksman tras los cambios de archivos", vim.log.levels.INFO)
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
                vim.notify("Oil: no se pudo guardar - " .. (err or "error desconocido"), vim.log.levels.ERROR)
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
    end, { desc = "Abrir Oil en la carpeta del archivo actual" })
  end,
}
