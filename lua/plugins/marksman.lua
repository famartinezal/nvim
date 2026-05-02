return {
  -- Marksman LSP integration for enhanced Markdown editing
  -- Works seamlessly with obsidian.nvim for hybrid functionality
  {
    "neovim/nvim-lspconfig",
    ft = { "markdown", "md" }, -- Only load for markdown files
    config = function()
      local lspconfig = require("lspconfig")
      
      -- Configure Marksman with robust error handling
      lspconfig.marksman.setup({
        offset_encoding = "utf-8",
        filetypes = { "markdown", "md" },
        root_dir = function(fname)
          -- Limit root directory to prevent Marksman from scanning entire home directory
          local util = require("lspconfig.util")
          
          -- First check for Obsidian vault (.obsidian folder)
          local obsidian_root = util.root_pattern(".obsidian")(fname)
          if obsidian_root then
            return obsidian_root
          end
          
          -- Check for git repository
          local git_root = util.find_git_ancestor(fname)
          if git_root then
            return git_root
          end
          
          -- Check for marksman config
          local marksman_root = util.root_pattern(".marksman.toml")(fname)
          if marksman_root then
            return marksman_root
          end
          
          -- Fallback: Use the directory containing the markdown file
          -- This prevents scanning the entire home directory
          return vim.fn.fnamemodify(fname, ":h")
        end,
        settings = {
          marksman = {
            completion = {
              wiki_links = true,
            },
            diagnostics = {
              unusedLinkReferences = "hint",
              referenceLinkWithoutDefinition = "warning",
            },
          },
        },
        on_attach = function(client, bufnr)
          -- Validate buffer before proceeding
          if not vim.api.nvim_buf_is_valid(bufnr) then
            return
          end
          
          -- Safety check for filetype
          local filetype = vim.api.nvim_buf_get_option(bufnr, "filetype")
          if not (filetype == "markdown" or filetype == "md") then
            return
          end
          
          -- Get buffer path safely
          local buf_path = vim.api.nvim_buf_get_name(bufnr)
          if buf_path == "" then
            return
          end
          
          -- Check if we're in Obsidian vault
          local obsidian_notes_path = vim.fn.expand("~/Dropbox/Notes")
          local is_obsidian_vault = buf_path:find(obsidian_notes_path, 1, true) ~= nil
          
          -- Base options for keymaps
          local opts = { buffer = bufnr, silent = true }
          
          if is_obsidian_vault then
            -- Obsidian vault specific keybindings with <leader>v prefix (View/Vim)
            -- Document diagnostics and health
            vim.keymap.set("n", "<leader>vd", vim.diagnostic.open_float, 
              vim.tbl_extend("force", opts, { desc = "📋 Show diagnostics" }))
            
            vim.keymap.set("n", "<leader>vD", vim.diagnostic.setloclist, 
              vim.tbl_extend("force", opts, { desc = "📋 List all diagnostics" }))
            
            vim.keymap.set("n", "<leader>ve", vim.diagnostic.goto_next, 
              vim.tbl_extend("force", opts, { desc = "⏭️ Next diagnostic" }))
            
            vim.keymap.set("n", "<leader>vE", vim.diagnostic.goto_prev, 
              vim.tbl_extend("force", opts, { desc = "⏮️ Previous diagnostic" }))
            
            -- Information and hover
            vim.keymap.set("n", "<leader>vh", vim.lsp.buf.hover, 
              vim.tbl_extend("force", opts, { desc = "📖 Hover information" }))
            
            vim.keymap.set("n", "<leader>vi", vim.lsp.buf.signature_help, 
              vim.tbl_extend("force", opts, { desc = "📝 Signature help" }))
            
            -- Navigation
            vim.keymap.set("n", "<leader>vg", vim.lsp.buf.definition, 
              vim.tbl_extend("force", opts, { desc = "🎯 Go to definition" }))
            
            vim.keymap.set("n", "<leader>vG", vim.lsp.buf.type_definition, 
              vim.tbl_extend("force", opts, { desc = "🏷️ Go to type definition" }))
            
            vim.keymap.set("n", "<leader>vI", vim.lsp.buf.implementation, 
              vim.tbl_extend("force", opts, { desc = "🔨 Go to implementation" }))
            
            vim.keymap.set("n", "<leader>vD", vim.lsp.buf.declaration, 
              vim.tbl_extend("force", opts, { desc = "📜 Go to declaration" }))
            
            -- References and search with snacks.picker integration
            vim.keymap.set("n", "<leader>vr", function()
              -- Try to use snacks.picker if available, fallback to LSP default
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("lsp_references", {
                  winopts = {
                    title = "LSP References (Marksman)",
                    title_pos = "center",
                  },
                  include_declaration = true,
                })
              else
                vim.lsp.buf.references()
              end
            end, vim.tbl_extend("force", opts, { desc = "🔗 Find references (Snacks)" }))
            
            vim.keymap.set("n", "<leader>vs", function()
              -- Workspace symbols with snacks.picker
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("lsp_workspace_symbols", {
                  winopts = {
                    title = "Workspace Symbols (Marksman)",
                    title_pos = "center",
                  },
                })
              else
                vim.lsp.buf.workspace_symbol()
              end
            end, vim.tbl_extend("force", opts, { desc = "🔍 Workspace symbols (Snacks)" }))
            
            vim.keymap.set("n", "<leader>vS", function()
              -- Document symbols with snacks.picker
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("lsp_document_symbols", {
                  winopts = {
                    title = "Document Symbols (Marksman)",
                    title_pos = "center",
                  },
                })
              else
                vim.lsp.buf.document_symbol()
              end
            end, vim.tbl_extend("force", opts, { desc = "📑 Document symbols (Snacks)" }))
            
            -- Refactoring and actions
            vim.keymap.set("n", "<leader>vR", vim.lsp.buf.rename, 
              vim.tbl_extend("force", opts, { desc = "✏️ Rename symbol" }))
            
            vim.keymap.set({ "n", "v" }, "<leader>va", vim.lsp.buf.code_action, 
              vim.tbl_extend("force", opts, { desc = "🔧 Code actions" }))
            
            vim.keymap.set("n", "<leader>vf", function()
              vim.lsp.buf.format({ async = true })
            end, vim.tbl_extend("force", opts, { desc = "📝 Format document" }))
            
            -- Workspace management
            vim.keymap.set("n", "<leader>vw", function()
              print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
            end, vim.tbl_extend("force", opts, { desc = "🗂️ List workspace folders" }))
            
            vim.keymap.set("n", "<leader>vW", vim.lsp.buf.add_workspace_folder, 
              vim.tbl_extend("force", opts, { desc = "➕ Add workspace folder" }))
            
            vim.keymap.set("n", "<leader>vX", vim.lsp.buf.remove_workspace_folder, 
              vim.tbl_extend("force", opts, { desc = "➖ Remove workspace folder" }))
            
            -- Completion and assistance
            vim.keymap.set("i", "<C-Space>", function()
              vim.lsp.buf.completion()
            end, vim.tbl_extend("force", opts, { desc = "🔤 Trigger completion" }))
            
            -- Enhanced markdown navigation with snacks.picker
            vim.keymap.set("n", "<leader>vn", function()
              -- Find markdown files in vault with snacks.picker
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("files", {
                  cwd = obsidian_notes_path,
                  glob = { "*.md", "*.markdown" },
                  winopts = {
                    title = "Markdown Files (Obsidian Vault)",
                    title_pos = "center",
                  },
                })
              else
                vim.notify("Snacks.picker not available", vim.log.levels.WARN)
              end
            end, vim.tbl_extend("force", opts, { desc = "📝 Navigate Markdown Files" }))
            
            -- Search in markdown files with content
            vim.keymap.set("n", "<leader>vN", function()
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("grep", {
                  cwd = obsidian_notes_path,
                  type_filter = "md",
                  winopts = {
                    title = "Search Markdown Content",
                    title_pos = "center",
                  },
                })
              else
                vim.notify("Snacks.picker not available", vim.log.levels.WARN)
              end
            end, vim.tbl_extend("force", opts, { desc = "🔍 Search Markdown Content" }))
            
            -- LSP info and debugging
            vim.keymap.set("n", "<leader>vl", function()
              vim.cmd("LspInfo")
            end, vim.tbl_extend("force", opts, { desc = "🔧 LSP info" }))
            
            vim.keymap.set("n", "<leader>vt", function()
              print("✅ Marksman LSP active on buffer: " .. bufnr)
              print("📁 File path: " .. buf_path)
              print("🏠 Obsidian vault detected")
            end, vim.tbl_extend("force", opts, { desc = "🧪 Test Marksman keymaps" }))
            
          else
            -- Standard LSP keybindings for non-Obsidian markdown files
            -- Note: K key is handled globally by consistent-hover.lua plugin
            vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
            vim.keymap.set("n", "gr", vim.lsp.buf.references, opts)
            vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
            vim.keymap.set({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, opts)
          end
          
          -- Universal formatting (works everywhere)
          if not is_obsidian_vault then
            vim.keymap.set("n", "<leader>vf", function()
              vim.lsp.buf.format({ async = true })
            end, vim.tbl_extend("force", opts, { desc = "Format document" }))
          end
        end,
      })
    end,
  },
  
  -- Optional: Enhanced markdown rendering with tree-sitter support
  -- This ensures proper syntax highlighting for code blocks within markdown
  {
    "nvim-treesitter/nvim-treesitter",
    optional = true,
    opts = function(_, opts)
      if opts.ensure_installed ~= "all" then
        opts.ensure_installed = opts.ensure_installed or {}
        vim.list_extend(opts.ensure_installed, { "markdown", "markdown_inline" })
      end
    end,
  },
}