local M = {}

function M.persistencia()
  local storage = require("trailblazer.storage")
  local runtime = require("trailblazer.trails.config").runtime
  local cwd = vim.fn.getcwd()
  local path = vim.fs.joinpath(storage.trailblazer_storage_path, storage.get_valid_file_name())
  local inicial = vim.uv.fs_stat(path)
  local cargado = not inicial or (runtime.should_auto_save and storage.trailblazer_cwd_storage.cwd == cwd)
  local grupo = vim.api.nvim_create_augroup("PersistenciaMarcadores", { clear = true })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = grupo,
    callback = function()
      local actual = vim.uv.fs_stat(path)
      local modificado = (inicial == nil) ~= (actual == nil)
        or (
          inicial
          and actual
          and (
            inicial.size ~= actual.size
            or inicial.mtime.sec ~= actual.mtime.sec
            or inicial.mtime.nsec ~= actual.mtime.nsec
          )
        )
      if vim.fn.getcwd() ~= cwd or modificado or not cargado then
        vim.notify("No se guardaron los marcadores: cambió el directorio o la sesión guardada.", vim.log.levels.WARN)
        return
      end
      local stacks = require("trailblazer.trails.stacks")
      if not inicial then
        stacks.add_stack()
        local hay_marcadores = false
        for _, stack in pairs(stacks.trail_mark_stack_list) do
          hay_marcadores = hay_marcadores or #stack.stack > 0
        end
        if not hay_marcadores then
          return
        end
      end
      require("trailblazer.trails.common").update_all_trail_mark_positions()
      storage.save_trailblazer_state_to_file(nil, nil, true)
    end,
  })
end

local function posicion(mark)
  if not mark.buf or not vim.api.nvim_buf_is_valid(mark.buf) or not vim.api.nvim_buf_is_loaded(mark.buf) then
    return nil
  end
  local ns = require("trailblazer.trails.config").nsid
  local pos = vim.api.nvim_buf_get_extmark_by_id(mark.buf, ns, mark.mark_id, {})
  return #pos == 2 and { pos[1] + 1, pos[2] } or nil
end

local function seleccionar(titulo, items, confirmar, mensaje_vacio)
  if #items == 0 then
    vim.notify(mensaje_vacio or "No hay marcadores disponibles.", vim.log.levels.INFO)
    return
  end
  Snacks.picker.pick({
    title = titulo,
    items = items,
    preview = "file",
    confirm = function(picker, item)
      picker:close()
      if item then
        confirmar(item)
      end
    end,
  })
end

function M.listar()
  local stacks = require("trailblazer.trails.stacks")
  local items = {}
  for _, mark in ipairs(stacks.current_trail_mark_stack) do
    local pos = posicion(mark)
    if pos then
      local nombre = vim.api.nvim_buf_get_name(mark.buf)
      local etiqueta = nombre ~= "" and vim.fn.fnamemodify(nombre, ":~:.") or "[Sin nombre]"
      local linea = vim.api.nvim_buf_get_lines(mark.buf, pos[1] - 1, pos[1], false)[1] or ""
      items[#items + 1] = {
        text = string.format("%s:%d:%d │ %s", etiqueta, pos[1], pos[2] + 1, vim.trim(linea)),
        buf = mark.buf,
        file = nombre ~= "" and nombre or nil,
        pos = pos,
        mark_id = mark.mark_id,
      }
    end
  end
  seleccionar("Marcadores", items, function(item)
    for index, mark in ipairs(stacks.current_trail_mark_stack) do
      if mark.mark_id == item.mark_id and mark.buf == item.buf and posicion(mark) then
        if require("trailblazer.trails.common").focus_win_and_buf_by_trail_mark_index(nil, index, false) then
          return
        end
        break
      end
    end
    vim.notify("El marcador ya no está disponible.", vim.log.levels.WARN)
  end)
end

function M.archivos()
  local archivos = {}
  for _, mark in ipairs(require("trailblazer.trails.stacks").current_trail_mark_stack) do
    if posicion(mark) then
      local nombre = vim.api.nvim_buf_get_name(mark.buf)
      if nombre ~= "" and vim.fn.filereadable(nombre) == 1 then
        local item = archivos[nombre] or { file = nombre, buf = mark.buf, count = 0 }
        item.count = item.count + 1
        archivos[nombre] = item
      end
    end
  end
  local items = {}
  for _, item in pairs(archivos) do
    item.text = string.format(
      "%s │ %d %s",
      vim.fn.fnamemodify(item.file, ":~:."),
      item.count,
      item.count == 1 and "marcador" or "marcadores"
    )
    items[#items + 1] = item
  end
  table.sort(items, function(a, b)
    return a.count == b.count and a.file < b.file or a.count > b.count
  end)
  seleccionar("Archivos con marcadores", items, function(item)
    if vim.fn.filereadable(item.file) == 1 then
      local ok
      if vim.api.nvim_buf_is_valid(item.buf) and vim.api.nvim_buf_is_loaded(item.buf) then
        ok = pcall(vim.api.nvim_set_current_buf, item.buf)
      else
        ok = pcall(vim.cmd.edit, { args = { item.file } })
      end
      if not ok then
        vim.notify("No se pudo abrir el archivo; revisa si hay cambios sin guardar.", vim.log.levels.WARN)
      end
    else
      vim.notify("El archivo ya no está disponible.", vim.log.levels.WARN)
    end
  end, "No hay archivos disponibles con marcadores.")
end

return M
