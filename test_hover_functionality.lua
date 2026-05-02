-- Test script for comprehensive hover functionality
-- Run with :luafile ~/.config/nvim/test_hover_functionality.lua

local function test_hover_comprehensive()
  print("=== COMPREHENSIVE HOVER FUNCTIONALITY TEST ===")
  print("Testing the new enhanced hover system...")
  print("")
  
  -- Test 1: Check if enhanced hover functions are loaded
  print("1. Testing function availability...")
  if _G.enhanced_hover_fallback then
    print("✅ enhanced_hover_fallback function is available")
  else
    print("❌ enhanced_hover_fallback function is NOT available")
  end
  
  if _G.show_hover_popup then
    print("✅ show_hover_popup function is available")
  else
    print("❌ show_hover_popup function is NOT available")
  end
  print("")
  
  -- Test 2: Check LSP handler configuration
  print("2. Testing LSP handler configuration...")
  local hover_handler = vim.lsp.handlers["textDocument/hover"]
  if hover_handler then
    print("✅ LSP hover handler is configured")
    print("   Handler type: " .. type(hover_handler))
  else
    print("❌ LSP hover handler is NOT configured")
  end
  print("")
  
  -- Test 3: Check current buffer and word
  local bufnr = vim.api.nvim_get_current_buf()
  local filetype = vim.bo[bufnr].filetype
  local word = vim.fn.expand("<cword>")
  
  print("3. Current context...")
  print("   Buffer: " .. bufnr)
  print("   Filetype: " .. filetype)
  print("   Word under cursor: '" .. (word or "NONE") .. "'")
  print("")
  
  -- Test 4: Check LSP clients
  print("4. Testing LSP client attachment...")
  local clients = vim.lsp.get_clients({ bufnr = bufnr })
  
  if #clients == 0 then
    print("⚠️  NO LSP clients attached - hover will use fallbacks only")
  else
    print("✅ Found " .. #clients .. " LSP client(s):")
    for i, client in ipairs(clients) do
      local supports_hover = client.supports_method("textDocument/hover")
      print(string.format("   %d. %s - Hover: %s", 
        i, client.name, supports_hover and "✅" or "❌"))
    end
  end
  print("")
  
  -- Test 5: Test fallback systems based on filetype
  print("5. Testing fallback systems for current filetype: " .. filetype)
  
  if filetype == "python" then
    print("   Testing Python fallbacks...")
    
    -- Test Python availability
    local python_available = vim.fn.executable("python3") == 1
    print("   python3 executable: " .. (python_available and "✅" or "❌"))
    
    if python_available and word and word ~= "" then
      print("   Testing pydoc for word: " .. word)
      local cmd = "python3 -c \"import pydoc; pydoc.help('" .. word .. "')\" 2>/dev/null"
      local result = vim.fn.system(cmd)
      local success = vim.v.shell_error == 0 and result ~= ""
      print("   pydoc result: " .. (success and "✅" or "❌"))
    end
    
  elseif filetype == "r" then
    print("   Testing R fallbacks...")
    
    -- Test R availability  
    local r_available = vim.fn.executable("R") == 1
    print("   R executable: " .. (r_available and "✅" or "❌"))
    
    if r_available and word and word ~= "" then
      print("   Testing R help for word: " .. word)
      local cmd = "R --slave --no-restore -e \"help('" .. word .. "')\" 2>/dev/null"
      local result = vim.fn.system(cmd)
      local success = vim.v.shell_error == 0 and result ~= ""
      print("   R help result: " .. (success and "✅" or "❌"))
    end
    
  elseif filetype == "rust" then
    print("   Testing Rust fallbacks...")
    
    -- Test Rust tools availability
    local cargo_available = vim.fn.executable("cargo") == 1
    local rustup_available = vim.fn.executable("rustup") == 1
    print("   cargo executable: " .. (cargo_available and "✅" or "❌"))
    print("   rustup executable: " .. (rustup_available and "✅" or "❌"))
    
  elseif filetype == "quarto" or filetype == "qmd" then
    print("   Testing Quarto/otter fallbacks...")
    
    -- Test otter.nvim availability
    local ok, otter = pcall(require, "otter")
    print("   otter.nvim loaded: " .. (ok and "✅" or "❌"))
    
    if ok and otter.ask_hover then
      print("   otter.ask_hover available: ✅")
    else
      print("   otter.ask_hover available: ❌")
    end
    
  else
    print("   No specific fallbacks for filetype: " .. filetype)
  end
  print("")
  
  -- Test 6: Test manual hover execution
  print("6. Testing manual hover execution...")
  if word and word ~= "" then
    print("   Attempting to call enhanced hover for word: " .. word)
    print("   (Check for floating window or error messages)")
    
    -- Call the hover function if it exists
    if _G.enhanced_hover then
      local success, err = pcall(_G.enhanced_hover)
      if success then
        print("   ✅ Enhanced hover called successfully")
      else
        print("   ❌ Enhanced hover failed: " .. tostring(err))
      end
    else
      -- Try the fallback directly
      if _G.enhanced_hover_fallback then
        local success, err = pcall(_G.enhanced_hover_fallback, filetype, word)
        if success then
          print("   ✅ Enhanced hover fallback called successfully")
        else
          print("   ❌ Enhanced hover fallback failed: " .. tostring(err))
        end
      else
        print("   ❌ No enhanced hover functions available")
      end
    end
  else
    print("   ⚠️  No word under cursor to test with")
  end
  print("")
  
  -- Test 7: Keymap verification
  print("7. Testing K key mapping...")
  local keymaps = vim.api.nvim_get_keymap("n")
  local k_mapping = nil
  
  for _, map in ipairs(keymaps) do
    if map.lhs == "K" then
      k_mapping = map
      break
    end
  end
  
  if k_mapping then
    print("   ✅ K key is mapped")
    print("   Description: " .. (k_mapping.desc or "No description"))
    print("   RHS: " .. (k_mapping.rhs or "Function callback"))
  else
    print("   ❌ K key is NOT mapped")
  end
  print("")
  
  print("=== TEST COMPLETE ===")
  print("")
  print("💡 Instructions:")
  print("1. Position cursor on a word and press 'K' to test hover")
  print("2. Test in different file types: .py, .r, .rs, .qmd")
  print("3. Check for floating windows with rounded borders")
  print("4. Verify fallbacks work when LSP is not available")
  print("")
  print("🔧 Debug commands:")
  print(":lua debug_lsp_hover()  -- Run detailed LSP diagnostics")
  print(":LspInfo               -- Check LSP client status")
  print(":lua vim.lsp.buf.hover() -- Test direct LSP hover")
end

-- Make the function available globally
_G.test_hover_comprehensive = test_hover_comprehensive

print("Hover test functions loaded!")
print("Run ':lua test_hover_comprehensive()' to test hover functionality")