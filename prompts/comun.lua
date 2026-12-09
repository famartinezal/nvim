-- Datos que usan las instrucciones de esta carpeta como ${comun.<nombre>}.
return {
  -- Cambios preparados en git (git add); si no hay, los cambios sin preparar.
  diff_git = function()
    local r = vim.system({ "git", "diff", "--no-ext-diff", "--staged" }, { text = true }):wait()
    local diff = r.stdout or ""
    if vim.trim(diff) == "" then
      diff = vim.system({ "git", "diff", "--no-ext-diff" }, { text = true }):wait().stdout or ""
    end
    return vim.trim(diff) ~= "" and diff or "(No hay cambios en git.)"
  end,
  -- Diagnósticos del LSP en las líneas seleccionadas.
  diagnosticos = function(args)
    local c = args.context
    local lista = require("codecompanion.helpers.code").get_diagnostics(c.start_line, c.end_line, c.bufnr)
    local t = {}
    for i, d in ipairs(lista) do
      t[#t + 1] = ("%d. Línea %d · %s · %s"):format(i, d.line_number, d.severity, d.message)
    end
    return #t > 0 and table.concat(t, "\n") or "(No hay diagnósticos en esas líneas.)"
  end,
}
