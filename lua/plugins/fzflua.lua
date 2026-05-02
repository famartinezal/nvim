-- FZF-Lua Configuration with Enhanced PDF and Document Search
-- Features:
-- - PDF text search with pdfgrep (<leader>f@) and ripgrep-all (<leader>fP)
-- - Persistent pickers (menus stay open after actions)
-- - Elegant path formatting with home directory icons
-- - Multiple document format support (PDF, DOCX, EPUB, etc.)
-- - Smart file finders for different file types
-- - Enhanced copy functionality with intelligent clipboard handling

return {
  "ibhagwan/fzf-lua",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  event = "VeryLazy", -- Load on VeryLazy instead of immediately
  priority = 500, -- Lower priority for better startup performance
  keys = {
    -- Explicit keymap definitions to ensure they're properly registered
    {
      "<leader>ff",
      function()
        require("fzf-lua").files()
      end,
      desc = "Find Files",
    },
    {
      "<leader>fg",
      function()
        require("fzf-lua").live_grep()
      end,
      desc = "Live Grep",
    },
    {
      "<leader>fr",
      function()
        require("fzf-lua").oldfiles()
      end,
      desc = "Recent Files",
    },
    {
      "<leader>fc",
      function()
        require("fzf-lua").commands()
      end,
      desc = "Commands",
    },
    {
      "<leader>fh",
      function()
        require("fzf-lua").help_tags()
      end,
      desc = "Help Tags",
    },
    -- Note: <leader>fz is defined in config function below due to custom implementation
  },
  opts = {
    winopts = {
      height = 1.0, -- Full screen height
      width = 1.0, -- Full screen width
      row = 0.0, -- Start from top
      col = 0.0, -- Start from left
      border = "none", -- No border to eliminate gaps
      preview = {
        default = "bat",
        border = "none",
        vertical = "down:50%",
        horizontal = "right:50%",
      },
    },
    fzf_opts = {
      ["--layout"] = "reverse-list",
      ["--info"] = "inline",
    },

    -- Use fzf-lua defaults - no custom configuration
    files = {},
    grep = {},
    live_grep = {},

    -- Minimal configuration - use all fzf-lua defaults
  },

  config = function(_, opts)
    require("fzf-lua").setup(opts)

    -- Create custom search commands immediately after fzf-lua setup

    -- Override bat previewer to handle directories
    local fzf = require("fzf-lua")
    local original_bat_cmd = fzf.defaults.previewers.bat.cmd
    fzf.defaults.previewers.bat.cmd = "sh"
    fzf.defaults.previewers.bat.args =
      '-c \'f="$1"; shift; if [ -d "$f" ]; then echo "[Directory]: $f" && ls -la "$f"; else batcat "$f" "$@"; fi\' _'

    -- Enhanced copy path function with intelligent clipboard handling
    local function get_line_and_path(selected, opts)
      if selected and #selected > 0 then
        local file = require("fzf-lua.path").entry_to_file(selected[1], opts)
        if file then
          local full_path = vim.fn.fnamemodify(file.path, ":p")
          -- Intelligent clipboard handling
          if vim.g.loaded_clipboard_provider or vim.fn.has("clipboard") == 1 then
            vim.fn.setreg("+", full_path)
          else
            vim.fn.setreg('"', full_path)
          end
          -- Format path elegantly for notification
          local display_path = full_path:gsub(vim.fn.expand("~"), "󰋜 ")
          display_path = display_path:gsub("/home/[^/]+", "󰋜 ")
          vim.notify("📋 Path copied: " .. display_path, vim.log.levels.INFO)
        end
      end
      return false -- Keep picker open
    end

    -- Specific copy function for file finders with transformed paths
    local function copy_file_path(selected, opts)
      if selected and #selected > 0 then
        local entry = selected[1]
        -- Extract the real path from the transformed display
        local real_path = entry
        -- If it has the arrow format, extract the real path
        if entry:match(" → ") then
          real_path = entry:match(" → (.+)$") or entry
        end
        -- If it starts with 󰋜, reconstruct the full path
        if entry:match("^󰋜 ") then
          local relative_path = entry:gsub("^󰋜 ", "")
          real_path = vim.fn.expand("~") .. "/" .. relative_path
        end

        local full_path = vim.fn.fnamemodify(real_path, ":p")

        -- Intelligent clipboard handling
        if vim.g.loaded_clipboard_provider or vim.fn.has("clipboard") == 1 then
          vim.fn.setreg("+", full_path)
        else
          vim.fn.setreg('"', full_path)
        end

        -- Format path elegantly for notification
        local display_path = full_path:gsub(vim.fn.expand("~"), "󰋜 ")
        display_path = display_path:gsub("/home/[^/]+", "󰋜 ")
        vim.notify("📋 Path copied: " .. display_path, vim.log.levels.INFO)
      end
      return false -- Keep picker open
    end

    -- Enhanced file finder with beautiful path formatting
    local function create_file_finder(extensions, prompt, icon, cmd_name, keymap, desc, disable_preview, opts)
      vim.api.nvim_create_user_command(cmd_name, function()
        local winopts = {
          title = prompt,
          title_pos = "center",
        }
        
        -- Disable preview for specific file types
        if disable_preview then
          winopts.preview = { hidden = "hidden" }
        end
        
        local fd_cmd = "fd --type f " .. table.concat(extensions, " ")
        if opts and opts.hidden then fd_cmd = fd_cmd .. " --hidden --follow" end
        if opts and opts.excludes then
          for _, ex in ipairs(opts.excludes) do
            fd_cmd = fd_cmd .. " --exclude " .. ex
          end
        end
        require("fzf-lua").files({
          cmd = fd_cmd,
          prompt = icon .. " " .. prompt .. " ⟩ ",
          winopts = winopts,
          cwd = opts and opts.cwd or nil,
          fzf_opts = {
            ["--prompt"] = icon .. " " .. prompt .. " ⟩ ",
          },
          -- Enhanced path formatting
          _fn_transform = function(x)
            -- Clean up home directory display
            local path = x:gsub(vim.fn.expand("~"), "󰋜 ")
            -- Clean up common paths
            path = path:gsub("/home/[^/]+", "󰋜 ")
            path = path:gsub("^./", "")
            return path
          end,
          actions = {
            ["default"] = function(selected, opts)
              -- Extract real path for file opening
              if selected and #selected > 0 then
                local entry = selected[1]
                local real_path = entry
                -- If it starts with 󰋜, reconstruct the full path
                if entry:match("^󰋜 ") then
                  local relative_path = entry:gsub("^󰋜 ", "")
                  real_path = vim.fn.expand("~") .. "/" .. relative_path
                end

                -- Open the file with the real path
                vim.cmd("edit " .. vim.fn.fnameescape(real_path))
              end
              return false -- Keep picker open
            end,
            ["ctrl-y"] = copy_file_path,
          },
        })
      end, { desc = desc })

      vim.keymap.set("n", keymap, ":" .. cmd_name .. "<CR>", { desc = desc })
    end

    -- Use consolidated file finder function for all file types
    create_file_finder(
      { "-e gpkg", "-e shp", "-e geojson", "-e kml", "-e gpx", "-e nc", "-e tif", "-e tiff" },
      "GeoData Files",
      "🌍",
      "FindGeoData",
      "<leader>fG",
      "Find geospatial data files",
      true -- Disable preview for geospatial files
    )

    create_file_finder({
      "-e ipynb",
      "-e R",
      "-e py",
      "-e rs",
      "-e qmd",
      "-e rmd",
      "-e jl",
      "-e lua",
      "-e js",
      "-e ts",
      "-e go",
      "-e cpp",
      "-e c",
      "-e java",
      "-e h",
    }, "Code Files", "💻", "FindCode", "<leader>fC", "Find code files") -- Preview enabled for code

    create_file_finder(
      { "-e yaml", "-e yml", "-e toml", "-e ini", "-e cfg", "-e conf" },
      "Config Files",
      "⚙️",
      "FindConfigs",
      "<leader>fX",
      "Find configuration files", -- Preview enabled for config files
      false,
      {
        cwd = vim.fn.stdpath("config"),
        hidden = true,
        excludes = { ".git", "lazy", "pack", "site", "node_modules", "__pycache__", ".cache", ".ruff_cache", "build", "dist", "target", "venv", ".venv" },
      }
    )

    create_file_finder(
      {
        "-e pdf",
        "-e docx",
        "-e doc",
        "-e rtf",
        "-e odt",
        "-e epub",
        "-e pptx",
        "-e ppt",
        "-e xlsx",
        "-e xls",
        "-e ods",
      },
      "Documents",
      "📄",
      "FindDocuments",
      "<leader>fD", -- Reassigning from data files to documents
      "Find document files (PDF, Office, etc.)" -- Preview enabled for documents
    )

    -- Update data files to use different key since we reassigned fD
    create_file_finder(
      { "-e csv", "-e json", "-e parquet", "-e h5", "-e nc", "-e zarr", "-e rda" },
      "Data Files",
      "📊",
      "FindDataFiles",
      "<leader>fd", -- Lowercase d for data
      "Find data science files",
      true -- Disable preview for data science files
    )

    -- TODOs removed - use standard <leader>fg live_grep instead

    -- PDF Text Search using ripgrep-all (rga) for better document support
    vim.api.nvim_create_user_command("RgaPDFSearch", function()
      -- Check if ripgrep-all is available
      if vim.fn.executable("rga") == 0 then
        vim.notify("❌ ripgrep-all (rga) not found. Install with: cargo install ripgrep_all", vim.log.levels.ERROR)
        return
      end

      -- Prompt user for search query
      vim.ui.input({ prompt = "📄 Search documents with rga: " }, function(query)
        if not query or query == "" then
          return
        end

        -- Enhanced search with ripgrep-all - supports PDF, DOCX, EPUB, etc.
        local cmd = string.format(
          "rga --line-number --no-heading --color=always --smart-case --max-count=1000 --type-add 'doc:*.{pdf,docx,doc,rtf,odt,epub,pptx,ppt,xlsx,xls}' --type doc %s .",
          vim.fn.shellescape(query)
        )

        require("fzf-lua").fzf_exec(cmd, {
          prompt = "📄 rga Search ⟩ ",
          winopts = {
            title = "Document Search (ripgrep-all)",
            title_pos = "center",
            height = 0.80, -- Optimal height for document search
            width = 0.90, -- Wider to better display document results
            row = 0.5, -- Center vertically
            col = 0.5, -- Center horizontally
            border = "rounded",
            preview = { hidden = "hidden" }, -- Disable preview for document search
          },
          actions = {
            ["default"] = function(selected, opts)
              if selected and #selected > 0 then
                local entry = selected[1]
                local filename = entry:match("^([^:]+):")
                if filename then
                  local full_path = vim.fn.fnamemodify(filename, ":p")
                  local escaped_filename = vim.fn.shellescape(full_path)
                  local open_cmd

                  -- Detect file type and use appropriate viewer
                  local extension = filename:match("%.([^%.]+)$")
                  if extension then
                    extension = extension:lower()
                    if extension == "pdf" then
                      if vim.fn.executable("evince") == 1 then
                        open_cmd = string.format("evince %s &", escaped_filename)
                      elseif vim.fn.executable("okular") == 1 then
                        open_cmd = string.format("okular %s &", escaped_filename)
                      elseif vim.fn.executable("zathura") == 1 then
                        open_cmd = string.format("zathura %s &", escaped_filename)
                      end
                    elseif extension:match("^(docx?|odt|rtf)$") then
                      if vim.fn.executable("libreoffice") == 1 then
                        open_cmd = string.format("libreoffice %s &", escaped_filename)
                      end
                    elseif extension:match("^(pptx?|odp)$") then
                      if vim.fn.executable("libreoffice") == 1 then
                        open_cmd = string.format("libreoffice %s &", escaped_filename)
                      end
                    elseif extension:match("^(xlsx?|ods|csv)$") then
                      if vim.fn.executable("libreoffice") == 1 then
                        open_cmd = string.format("libreoffice %s &", escaped_filename)
                      end
                    elseif extension == "epub" then
                      if vim.fn.executable("calibre") == 1 then
                        open_cmd = string.format("ebook-viewer %s &", escaped_filename)
                      end
                    end

                    -- Fallback to xdg-open
                    if not open_cmd and vim.fn.executable("xdg-open") == 1 then
                      open_cmd = string.format("xdg-open %s &", escaped_filename)
                    end
                  end

                  if open_cmd then
                    vim.fn.system(open_cmd)
                    vim.notify("📖 Opening: " .. vim.fn.fnamemodify(filename, ":t"), vim.log.levels.INFO)
                  else
                    vim.notify("❌ No suitable viewer found for: " .. filename, vim.log.levels.ERROR)
                  end
                end
              end
              return false -- Keep picker open
            end,
            ["ctrl-y"] = function(selected, opts)
              if selected and #selected > 0 then
                local entry = selected[1]
                local filename = entry:match("^([^:]+):")

                if filename and filename ~= "" then
                  local full_path = vim.fn.fnamemodify(filename, ":p")

                  -- Copy to clipboard
                  if vim.g.loaded_clipboard_provider or vim.fn.has("clipboard") == 1 then
                    vim.fn.setreg("+", full_path)
                  else
                    vim.fn.setreg('"', full_path)
                  end

                  -- Format path elegantly for notification
                  local display_path = full_path:gsub(vim.fn.expand("~"), "󰋜 ")
                  display_path = display_path:gsub("/home/[^/]+", "󰋜 ")
                  vim.notify("📋 Document path copied: " .. display_path, vim.log.levels.INFO)
                else
                  vim.notify("❌ Could not extract filename from: " .. entry, vim.log.levels.ERROR)
                end
              end
              return false -- Keep picker open
            end,
            ["ctrl-e"] = function(selected, opts)
              if selected and #selected > 0 then
                local entry = selected[1]
                local filename = entry:match("^([^:]+):")
                if filename then
                  local full_path = vim.fn.fnamemodify(filename, ":p")
                  -- Try to open in Neovim (useful for text-based documents)
                  vim.cmd("edit " .. vim.fn.fnameescape(full_path))
                  vim.notify("📝 Opened in Neovim: " .. vim.fn.fnamemodify(filename, ":t"), vim.log.levels.INFO)
                end
              end
              return false -- Keep picker open
            end,
          },
        })
      end)
    end, { desc = "Search in documents using ripgrep-all (PDF, DOCX, EPUB, etc.)" })

    -- Additional keymaps (core keymaps now defined in keys section above)

    -- Zoxide integration (moved from zoxide.lua to avoid conflicts)
    vim.keymap.set("n", "<leader>fz", function()
      -- Get zoxide list without scores
      local handle = io.popen("zoxide query --list 2>/dev/null")
      if not handle then
        vim.notify("Zoxide not available", vim.log.levels.WARN)
        return
      end

      local result = handle:read("*a")
      handle:close()

      local dirs = {}
      for line in result:gmatch("[^\r\n]+") do
        -- Extract just the path, ignore scores if present
        local path = line:match("^[%d%.]* *(.+)") or line
        if path and path ~= "" then
          -- Format path nicely
          local formatted_path = path:gsub(vim.fn.expand("~"), "󰋜 ")
          formatted_path = formatted_path:gsub("/home/[^/]+", "󰋜 ")
          table.insert(dirs, formatted_path .. " → " .. path) -- Show formatted but keep original for action
        end
      end

      require("fzf-lua").fzf_exec(dirs, {
        prompt = "🗂️  Zoxide ⟩ ",
        winopts = {
          title = "Zoxide Directories",
          title_pos = "center",
        },
        actions = {
          ["default"] = function(selected, opts)
            if selected and #selected > 0 then
              -- Extract original path from formatted display
              local display_line = selected[1]
              local path = display_line:match(" → (.+)$") or display_line
              vim.cmd("cd " .. vim.fn.fnameescape(path))
              vim.notify("📁 Changed to: " .. vim.fn.fnamemodify(path, ":t"), vim.log.levels.INFO)
            end
          end,
          ["ctrl-y"] = function(selected, opts)
            if selected and #selected > 0 then
              -- Extract original path from formatted display
              local display_line = selected[1]
              local path = display_line:match(" → (.+)$") or display_line
              vim.fn.setreg("+", path)
              vim.notify("📋 Path copied: " .. vim.fn.fnamemodify(path, ":t"), vim.log.levels.INFO)
            end
            return false -- Keep picker open
          end,
        },
      })
    end, { desc = "Search zoxide directories" })

    -- TODO search keymaps are provided by enhancements.lua using Snacks.picker

    -- Additional keymaps (file finders now handled by consolidated function above)
    vim.keymap.set("n", "<leader>fP", ":RgaPDFSearch<CR>", { desc = "Search documents (ripgrep-all)" })

    -- Smart Open - project-aware file finding
    vim.keymap.set("n", "<leader>fo", function()
      local in_git = vim.fn.system("git rev-parse --is-inside-work-tree 2>/dev/null"):find("true")

      if in_git then
        require("fzf-lua").git_files()
      else
        require("fzf-lua").files()
      end
    end, { desc = "Smart Open (Git-aware)" })
  end,
}
