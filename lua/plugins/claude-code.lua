-- Claude Code se ejecuta en un panel de Herdr, no dentro de Neovim.
-- Este plugin solo los conecta: Claude ve el archivo y la selección, y sus cambios
-- se revisan aquí. Si Claude ya estaba abierto, se conecta con /ide.

-- Va al Claude de esta pestaña o de este espacio; si no hay, abre uno a la derecha
local function ir_a_claude()
  if vim.env.HERDR_ENV ~= "1" then
    vim.notify("Neovim no está dentro de Herdr", vim.log.levels.WARN, { title = "Claude Code" })
    return
  end
  local function herdr(...)
    local r = vim.system({ vim.env.HERDR_BIN_PATH or "herdr", ... }, { text = true }):wait(5000)
    local ok, datos = pcall(vim.json.decode, r.stdout or "")
    return ok and datos.result or {}
  end
  local elegido
  for _, a in ipairs(herdr("agent", "list").agents or {}) do
    if a.agent == "claude" and a.workspace_id == vim.env.HERDR_WORKSPACE_ID then
      if a.tab_id == vim.env.HERDR_TAB_ID then
        elegido = a.pane_id
        break
      end
      elegido = elegido or a.pane_id
    end
  end
  if elegido then
    herdr("agent", "focus", elegido)
    return
  end
  local r = herdr("pane", "split", "--pane", vim.env.HERDR_PANE_ID, "--direction", "right", "--cwd", vim.fn.getcwd())
  if r.pane then
    herdr("pane", "run", r.pane.pane_id, "claude --ide")
  end
end

-- Acepta o rechaza el cambio que propuso Claude aunque el cursor no esté en la ventana del diff
-- (antes no hacía nada y solo avisaba en inglés «No active diff found in current buffer»).
local function resolver_cambio(comando)
  local function es_diff(buf)
    return vim.b[buf].claudecode_diff_tab_name ~= nil
  end
  if not es_diff(vim.api.nvim_get_current_buf()) then
    local encontrado
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if es_diff(vim.api.nvim_win_get_buf(win)) then
        encontrado = win
        break
      end
    end
    if not encontrado then
      vim.notify("No hay ningún cambio de Claude pendiente en esta pestaña", vim.log.levels.WARN, { title = "Claude Code" })
      return
    end
    vim.api.nvim_set_current_win(encontrado)
  end
  vim.cmd(comando)
  -- Claude escribe el archivo un momento después: se recarga para no ver (ni guardar) la versión vieja
  for _, ms in ipairs({ 500, 1500, 3000 }) do
    vim.defer_fn(function() vim.cmd("silent! checktime") end, ms)
  end
end

return {
  "coder/claudecode.nvim",
  event = "VeryLazy", -- debe estar cargado para que Claude pueda encontrar este Neovim
  opts = {
    terminal = { provider = "none" },
    -- Los cambios que propone Claude se ven dentro del archivo, en un solo búfer:
    -- líneas nuevas en verde y borradas en rojo. Se aceptan con :w o <leader>aa.
    diff_opts = { layout = "unified" },
  },
  config = function(_, opts)
    require("claudecode").setup(opts)
    -- Con selección enviada (<leader>as), solo se aplica lo que cambia dentro de ella
    require("config.ia_proteccion").claudecode()
    -- Ctrl+Enter acepta el cambio de Claude y Esc lo rechaza, como en Copilot y CodeCompanion
    vim.api.nvim_create_autocmd("User", {
      pattern = "ClaudeCodeDiffOpened",
      group = vim.api.nvim_create_augroup("claude_ctrl_enter", { clear = true }),
      callback = function(ev)
        local win = ev.data and ev.data.diff_window
        if win and vim.api.nvim_win_is_valid(win) then
          local buf = vim.api.nvim_win_get_buf(win)
          vim.keymap.set("n", "<C-CR>", function() resolver_cambio("ClaudeCodeDiffAccept") end,
            { buffer = buf, desc = "Aceptar cambio de Claude" })
          vim.keymap.set("n", "<Esc>", function() resolver_cambio("ClaudeCodeDiffDeny") end,
            { buffer = buf, desc = "Rechazar cambio de Claude" })
        end
      end,
    })
  end,
  keys = {
    { "<leader>ac", ir_a_claude, desc = "Ir a Claude (Herdr)" },
    { "<leader>ai", "<cmd>ClaudeCodeStatus<cr>", desc = "Ver conexión con Claude" },
    {
      "<leader>ab",
      function()
        require("config.ia_proteccion").claude_seleccion = nil -- el archivo completo: sin límite de selección
        vim.cmd("ClaudeCodeAdd %")
      end,
      desc = "Enviar este archivo a Claude",
    },
    {
      "<leader>as",
      function()
        -- Se recuerda la selección: de los cambios de Claude en ese archivo, solo se aplican los de dentro
        require("config.ia_proteccion").recordar_seleccion_claude()
        vim.cmd("ClaudeCodeSend")
      end,
      mode = "v",
      desc = "Enviar selección a Claude",
    },
    {
      "<leader>as",
      "<cmd>ClaudeCodeTreeAdd<cr>",
      desc = "Enviar archivo a Claude",
      ft = { "oil", "minifiles" },
    },
    { "<leader>aa", function() resolver_cambio("ClaudeCodeDiffAccept") end, desc = "Aceptar cambio de Claude" },
    { "<leader>ad", function() resolver_cambio("ClaudeCodeDiffDeny") end, desc = "Rechazar cambio de Claude" },
  },
}
