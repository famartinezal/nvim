-- Datos que usan las instrucciones de esta carpeta como ${comun.<nombre>}.
return {
  -- Forma de responder en el chat: corta, sencilla y rigurosa. Se cambia aquí para todas.
  estilo = table.concat({
    "Forma de responder:",
    "- Empieza por la conclusión en una o dos frases; luego, solo lo necesario."
      .. " Sin introducciones, repeticiones ni resúmenes al final.",
    "- Usa lenguaje sencillo. Cuando ayude a entender, da un ejemplo corto y concreto:"
      .. " unos pocos valores de entrada y salida, o una o dos líneas de código.",
    "- Conserva los nombres técnicos originales y explícalos en pocas palabras la primera vez.",
    "- No renuncies al rigor: sé exacto en términos, unidades, CRS y supuestos estadísticos."
      .. " Distingue lo seguro de lo probable; si algo depende del contexto o no lo sabes, dilo."
      .. " No inventes funciones, parámetros, referencias ni resultados.",
  }, "\n"),
  -- Forma de responder cuando la IA edita el archivo: solo código, comentarios breves.
  estilo_codigo = table.concat({
    "Forma de responder: entrega solo el código, sin explicaciones fuera de él.",
    "Si agregas comentarios, que sean breves, en español sencillo y con tildes, y que expliquen"
      .. " el porqué, no lo obvio. Conserva los nombres técnicos originales.",
    "No inventes funciones ni parámetros: usa solo los que existen en el lenguaje o la librería que ya usa el archivo.",
  }, "\n"),
  -- Cambios preparados en git (git add); si no hay, los cambios sin preparar.
  diff_git = function()
    local r = vim.system({ "git", "diff", "--no-ext-diff", "--staged" }, { text = true }):wait()
    local diff = r.stdout or ""
    if vim.trim(diff) == "" then
      diff = vim.system({ "git", "diff", "--no-ext-diff" }, { text = true }):wait().stdout or ""
    end
    return vim.trim(diff) ~= "" and diff or "(No hay cambios en git.)"
  end,
  -- Código a enviar: la selección visual si la hay; si no, el archivo completo.
  -- (Sin selección, ${context.code} queda vacío y la IA no recibiría código.)
  codigo = function(args)
    local c = args.context
    if c.is_visual then
      return table.concat(c.lines or {}, "\n")
    end
    return table.concat(vim.api.nvim_buf_get_lines(c.bufnr, 0, -1, false), "\n")
  end,
  -- Diagnósticos del LSP en las líneas seleccionadas (o en todo el archivo si no hay selección).
  diagnosticos = function(args)
    local c = args.context
    local desde, hasta = c.start_line, c.end_line
    if not c.is_visual then
      desde, hasta = 1, vim.api.nvim_buf_line_count(c.bufnr)
    end
    local lista = require("codecompanion.helpers.code").get_diagnostics(desde, hasta, c.bufnr)
    local t = {}
    for i, d in ipairs(lista) do
      t[#t + 1] = ("%d. Línea %d · %s · %s"):format(i, d.line_number, d.severity, d.message)
    end
    local donde = c.is_visual and "en esas líneas" or "en el archivo"
    return #t > 0 and table.concat(t, "\n") or ("(No hay diagnósticos " .. donde .. ".)")
  end,
}
