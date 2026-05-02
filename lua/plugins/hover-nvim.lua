return {
  {
    "lewis6991/hover.nvim",
    dependencies = {},
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      -- Usaremos exclusivamente el proveedor LSP para hover
      providers = { 'hover.providers.lsp' },
      preview_opts = { border = "rounded" },
      preview_window = true,  -- Re-presionar K mueve a preview-window persistente
      title = true,
      mouse_providers = { 'hover.providers.lsp' },
      mouse_delay = 1000,
    },
    config = function(_, opts)
      -- Forzar proveedor LSP (cumple con el diseño solicitado)
      opts.providers = opts.providers or { 'hover.providers.lsp' }
      require("hover").setup(opts)

      -- Forward declare fallback_result for provider closure
      local fallback_result

      -- Note: no custom provider registration to avoid extra labels/noise

      -- Helpers for floating windows
      local function list_float_wins()
        local wins = {}
        for _, w in ipairs(vim.api.nvim_list_wins()) do
          local c = vim.api.nvim_win_get_config(w)
          if c and c.relative and c.relative ~= "" then table.insert(wins, w) end
        end
        return wins
      end
      local function count_floats() return #list_float_wins() end
      local function diff_new_float(before)
        -- return the first win id in 'after' not present in 'before'
        local before_set = {}
        for _, w in ipairs(before or {}) do before_set[w] = true end
        for _, w in ipairs(list_float_wins()) do
          if not before_set[w] then return w end
        end
        return nil
      end
      local function is_win_meaningful(win)
        if not win or not vim.api.nvim_win_is_valid(win) then return false end
        local buf = vim.api.nvim_win_get_buf(win)
        if not buf or not vim.api.nvim_buf_is_valid(buf) then return false end
        local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
        if not lines or #lines == 0 then return false end
        -- Trim and collect non-empty lines
        local nonempty = {}
        for _, l in ipairs(lines) do
          local s = (l or ''):gsub('^%s+', ''):gsub('%s+$', '')
          if s ~= '' then table.insert(nonempty, s) end
        end
        if #nonempty == 0 then return false end
        -- Heuristic: ignore trivial "no result" style popups (otter, empty LSP)
        if #nonempty <= 2 then
          local joined = table.concat(nonempty, ' '):lower()
          if joined:match('^no[%s%-]') or joined:find('no result', 1, true) or joined:find('no documentation', 1, true)
             or joined:find('no hover', 1, true) or joined:find('otter', 1, true) then
            return false
          end
        end
        return true
      end

      -- Inline lightweight fallback providers (migrated from utils/hover_fallback.lua)
      -- Keep scope local to avoid polluting the global namespace
      local function sanitize_text(s)
        if s == nil then return "" end
        if type(s) == "table" then
          local out = {}
          for i, v in ipairs(s) do out[i] = sanitize_text(v) end
          return out
        end
        s = tostring(s)
        if s == "" then return s end
        s = s:gsub("\r\n", "\n")
        s = s:gsub("%z", "")
        s = s:gsub("\27%[[0-9;?]*[%a~]", "")
        s = s:gsub("\27%[[0-9;?]*[ -/]*[@-~]", "")
        s = s:gsub("\27%].-", "")
        s = s:gsub("\27%].-\\", "")
        s = s:gsub("\27P.-\\", "")
        local bs = string.char(8)
        local changed = true
        while changed do local r; s, r = s:gsub("." .. bs, ""); changed = r > 0 end
        s = s:gsub("\r", "")
        return s
      end

      -- Portable pattern escape (vim.pesc may not exist in all versions)
      local function pesc(s)
        if vim.pesc then return vim.pesc(s) end
        return (s or ""):gsub("(%W)", "%%%1")
      end

      local function open_float(title, content, syntax)
        content = sanitize_text(content or "")
        local lines
        if type(content) == "table" then
          lines = {}
          local function push_line(s)
            s = tostring(s)
            if s == "" then lines[#lines + 1] = ""; return end
            for _, l in ipairs(vim.split(s, "\n", { plain = true })) do lines[#lines + 1] = l end
          end
          for _, v in ipairs(content) do push_line(v) end
        else
          lines = vim.split(content, "\n", { plain = true })
        end
        local buf = vim.api.nvim_create_buf(false, true)
        vim.bo[buf].bufhidden = "wipe"
        vim.bo[buf].buftype = "nofile"
        if syntax then vim.bo[buf].filetype = syntax end
        vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
        vim.bo[buf].modifiable = false

        local cols = vim.o.columns
        local lines_total = vim.o.lines
        local width = math.max(40, math.min(120, math.floor(cols * 0.88)))
        local height = math.max(10, math.min(30, math.floor(lines_total * 0.5)))
        local opts_float = {
          relative = "cursor",
          width = width,
          height = height,
          row = 1,
          col = 0,
          style = "minimal",
          border = "rounded",
          title = title or " Documentation ",
          title_pos = "center",
          focusable = true,
        }
        local src_buf = vim.api.nvim_get_current_buf()
        local win = vim.api.nvim_open_win(buf, false, opts_float)
        vim.wo[win].wrap = true
        vim.wo[win].linebreak = true

        -- Close on q/Esc from float
        vim.keymap.set("n", "q", function() if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end end,
          { buffer = buf, nowait = true, silent = true })
        vim.keymap.set("n", "<Esc>", function() if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end end,
          { buffer = buf, nowait = true, silent = true })
        vim.api.nvim_create_autocmd("InsertEnter", { once = true, callback = function()
          if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
        end })
        -- Close from source buffer with 'q'
        local function teardown()
          pcall(vim.keymap.del, "n", "q", { buffer = src_buf })
        end
        vim.keymap.set("n", "q", function()
          if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
          teardown()
        end, { buffer = src_buf, nowait = true, silent = true })
        vim.api.nvim_create_autocmd("WinClosed", { once = true, callback = function(arg)
          local closed = tonumber(arg.match); if closed == win then teardown() end
        end })
        return true
      end

      local function get_dotted_symbol_at(bufnr, pos)
        bufnr = bufnr or vim.api.nvim_get_current_buf()
        local row = (pos and pos[1]) or vim.api.nvim_win_get_cursor(0)[1]
        local col = (pos and pos[2]) or vim.api.nvim_win_get_cursor(0)[2]
        local line = (vim.api.nvim_buf_get_lines(bufnr, row - 1, row, false)[1]) or ""
        local left, right = col + 1, col + 1
        local len = #line
        local function is_dotted_char(ch) return ch:match("[%w_.]") ~= nil end
        while left > 1 and is_dotted_char(line:sub(left - 1, left - 1)) do left = left - 1 end
        while right <= len and is_dotted_char(line:sub(right, right)) do right = right + 1 end
        local sym = line:sub(left, right - 1)
        sym = sym:gsub("^%.*", ""):gsub("%.*$", "")
        return sym ~= "" and sym or nil
      end

      -- Minimal but useful fallbacks for Python, R, Lua and Rust
      -- Detect Quarto chunk language
      local function quarto_chunk_lang(buf, row)
        buf = buf or vim.api.nvim_get_current_buf()
        row = row or vim.api.nvim_win_get_cursor(0)[1]
        local lines = vim.api.nvim_buf_get_lines(buf, 0, row, false)
        for i = row, 1, -1 do
          local l = lines[i]
          if l then
            local m = l:match('^```%{(.-)%}')
            if m then
              local lang = m:match('^%s*([%w_%-%.]+)')
              if lang then return lang:lower() end
            end
            local m2 = l:match('^```%s*([%w_%-%.]+)%s*$')
            if m2 then return m2:lower() end
            if l:match('^```%s*$') then break end
          end
        end
        return nil
      end

      -- Treesitter helpers (optional)
      local function ts_utils()
        local ok, tsu = pcall(require, 'nvim-treesitter.ts_utils')
        return ok and tsu or nil
      end

      local function py_ts_doc()
        local tsu = ts_utils(); if not tsu then return nil end
        local node = tsu.get_node_at_cursor(); if not node then return nil end
        local function is_target(n)
          local t = n:type()
          return t == 'function_definition' or t == 'class_definition'
        end
        while node and not is_target(node) do node = node:parent() end
        if not node then return nil end
        local bufnr = vim.api.nvim_get_current_buf()
        local sr = { node:range() }
        local def_line = (vim.api.nvim_buf_get_lines(bufnr, sr[1], sr[1] + 1, false)[1] or ''):gsub('^%s+', '')
        local kind = (node:type() == 'class_definition') and 'Class' or 'Function'
        local block
        for i = 0, (node:child_count() - 1) do
          local ch = node:child(i)
          if ch and ch:type() == 'block' then block = ch; break end
        end
        local doc
        if block then
          for i = 0, math.min(6, block:child_count() - 1) do
            local st = block:child(i)
            if st and st:type() == 'expression_statement' then
              local ex = st:child(0)
              if ex and (ex:type() == 'string' or ex:type() == 'string_content') then
                local sr0, _, er0, _ = ex:range()
                doc = table.concat(vim.api.nvim_buf_get_lines(bufnr, sr0, er0 + 1, false), '\n')
                break
              end
            end
          end
        end
        local name = (def_line:match('^def%s+([%w_]+)') or def_line:match('^class%s+([%w_]+)') or 'object')
        local title = string.format('Python %s: %s', kind, name)
        local content
        if doc and doc ~= '' then
          content = { 'Signature:', '```python', def_line, '```', '', 'Doc:', doc }
        else
          content = { 'Signature:', '```python', def_line, '```' }
        end
        return title, content, 'markdown'
      end

      -- Simple Python local definition/doc lookup (fallback when TS not available)
      local function py_local_def(bufnr, pos, word)
        if not word or word == '' then return nil end
        bufnr = bufnr or vim.api.nvim_get_current_buf()
        local total = vim.api.nvim_buf_line_count(bufnr)
        local cur = (pos and pos[1]) or vim.api.nvim_win_get_cursor(0)[1]
        local max_scan = 2000
        local start = math.max(1, cur - max_scan)
        local def_line_idx, def_text, def_indent, kind
        for i = cur, start, -1 do
          local line = vim.api.nvim_buf_get_lines(bufnr, i - 1, i, false)[1] or ''
          local indent = line:match('^(%s*)') or ''
          if line:match('^%s*def%s+' .. pesc(word) .. '%s*%b()') then
            def_line_idx, def_text, def_indent, kind = i, line, #indent, 'Function'; break
          end
          if line:match('^%s*class%s+' .. pesc(word) .. '%s*[%(:]') then
            def_line_idx, def_text, def_indent, kind = i, line, #indent, 'Class'; break
          end
        end
        if not def_line_idx then return nil end
        -- Attempt to read docstring directly below definition (first statement in block)
        local doc_lines = {}
        local in_doc, delim
        for i = def_line_idx + 1, math.min(def_line_idx + 50, total) do
          local line = vim.api.nvim_buf_get_lines(bufnr, i - 1, i, false)[1] or ''
          local ind = #(line:match('^(%s*)') or '')
          if not in_doc then
            if line:match('^%s*$') then
              -- skip blank lines before docstring
            else
              if ind <= def_indent then break end
              local dq = line:find('"""', 1, true)
              local sq = line:find("'''", 1, true)
              if dq or sq then
                in_doc = true; delim = dq and '"""' or "'''"
                -- capture after opening delimiter
                local pos = (dq or sq)
                local rest = line:sub(pos + 3)
                local close = rest:find(delim, 1, true)
                if close then
                  -- single-line docstring
                  local doc = rest:sub(1, close - 1)
                  if doc ~= '' then table.insert(doc_lines, doc) end
                  break
                else
                  if rest ~= '' then table.insert(doc_lines, rest) end
                end
              else
                break
              end
            end
          else
            local close = line:find(delim, 1, true)
            if close then
              local before = line:sub(1, close - 1)
              if before ~= '' then table.insert(doc_lines, before) end
              break
            else
              table.insert(doc_lines, line)
            end
          end
        end
        local title = string.format('Python %s: %s', kind, word)
        local content = { 'Signature:', '```python', def_text:gsub('^%s+',''), '```' }
        if #doc_lines > 0 then
          table.insert(content, '')
          table.insert(content, 'Doc:')
          table.insert(content, table.concat(doc_lines, '\n'))
        end
        return title, content, 'markdown'
      end

      local function lua_ts_doc()
        local tsu = ts_utils(); if not tsu then return nil end
        local node = tsu.get_node_at_cursor(); if not node then return nil end
        local function is_target(n)
          local t = n:type()
          return t == 'function_declaration' or t == 'function_definition' or t == 'function_statement'
              or t == 'variable_declaration' or t == 'assignment' or t == 'field' or t == 'method_index'
              or t == 'table_constructor' or t == 'identifier'
        end
        while node and not is_target(node) do node = node:parent() end
        if not node then return nil end
        local bufnr = vim.api.nvim_get_current_buf()
        local sr = { node:range() }
        local sigline = (vim.api.nvim_buf_get_lines(bufnr, sr[1], sr[1] + 1, false)[1] or ''):gsub('^%s+', '')
        local function parse_lua_construct(line)
          local name, params, ctype
          name, params = line:match('^local%s+function%s+([%w_%.:]+)%s*%((.-)%)'); if name then ctype = 'local function' end
          if not name then name, params = line:match('^function%s+([%w_%.:]+)%s*%((.-)%)'); if name then ctype = 'function' end end
          if not name then name, params = line:match('^local%s+([%w_%.:]+)%s*=%s*function%s*%((.-)%)'); if name then ctype = 'function assignment' end end
          if not name then name, params = line:match('^([%w_%.:]+)%s*=%s*function%s*%((.-)%)'); if name then ctype = 'function assignment' end end
          if not name then name = line:match('^local%s+([%w_%.:]+)%s*='); if name then ctype = 'local variable' end end
          if not name then name = line:match('^([%w_%.:]+)%s*='); if name then ctype = 'variable' end end
          return name, params, ctype
        end
        local name, params, ctype = parse_lua_construct(sigline)
        if not name then
          local lines = vim.api.nvim_buf_get_lines(bufnr, sr[1], math.min(sr[1] + 5, vim.api.nvim_buf_line_count(bufnr)), false)
          for _, l in ipairs(lines) do
            local n, p, ct = parse_lua_construct(l:gsub('^%s+', ''))
            if n then name, params, ctype, sigline = n, p, ct, l:gsub('^%s+', '') break end
          end
        end
        local content = {}
        local title = name or 'Lua'
        if sigline and sigline ~= '' then
          content[#content + 1] = '```lua'
          content[#content + 1] = sigline
          content[#content + 1] = '```'
        end
        -- Doc comments above
        local cur = vim.api.nvim_win_get_cursor(0)[1]
        local start = math.max(1, cur - 60)
        local docs_rev = {}
        for i = cur - 1, start, -1 do
          local l = vim.api.nvim_buf_get_lines(bufnr, i - 1, i, false)[1] or ''
          if l:match('^%s*%-%-') then docs_rev[#docs_rev + 1] = l:gsub('^%s*%-%-+%s?', '') elseif #docs_rev > 0 then break end
        end
        if #docs_rev > 0 then
          -- reverse to restore top-down order
          local docs = {}
          for i = #docs_rev, 1, -1 do docs[#docs + 1] = docs_rev[i] end
          content[#content + 1] = ''
          content[#content + 1] = table.concat(docs, '\n')
        end
        if #content > 0 then return title, content, 'markdown' end
        return nil
      end

      local function rust_ts_doc()
        local tsu = ts_utils(); if not tsu then return nil end
        local node = tsu.get_node_at_cursor(); if not node then return nil end
        local function is_target(n)
          local t = n:type()
          return t == 'function_item' or t == 'struct_item' or t == 'enum_item' or t == 'impl_item' or t == 'trait_item'
        end
        while node and not is_target(node) do node = node:parent() end
        if not node then return nil end
        local bufnr = vim.api.nvim_get_current_buf()
        local sr, _, er = node:range()
        local sig = vim.api.nvim_buf_get_lines(bufnr, sr, math.min(er + 1, sr + 2), false)
        local content = {}
        if sig and #sig > 0 then
          content[#content + 1] = '```rust'
          content[#content + 1] = sig[1]:gsub('%s+$','')
          content[#content + 1] = '```'
        end
        -- Doc comments (///) above
        local cur = vim.api.nvim_win_get_cursor(0)[1]
        local start = math.max(1, cur - 80)
        local docs_rev = {}
        for i = cur - 1, start, -1 do
          local l = vim.api.nvim_buf_get_lines(bufnr, i - 1, i, false)[1] or ''
          if l:match('^%s*///') then docs_rev[#docs_rev + 1] = l:gsub('^%s*///%s?', '') elseif #docs_rev > 0 then break end
        end
        if #docs_rev > 0 then
          local docs = {}
          for i = #docs_rev, 1, -1 do docs[#docs + 1] = docs_rev[i] end
          content[#content + 1] = ''
          content[#content + 1] = table.concat(docs, '\n')
        end
        if #content > 0 then return 'Rust', content, 'markdown' end
        return nil
      end

      local function r_help(topic)
        if vim.fn.executable('R') ~= 1 then return false end
        topic = topic or vim.fn.expand('<cword>')
        if not topic or topic == '' then return false end
        local esc = topic:gsub("'", "\\'")
        -- Try across all installed packages and render Rd -> text
        local rc = string.format([=[R --slave --no-restore -e "try({ t <- utils::help('%s', try.all.packages=TRUE); if(length(t)>0){ f <- utils:::.getHelpFile(t[[1]]); con <- textConnection('out','w'); tools::Rd2txt(f, out=con); close(con); cat(paste(out, collapse='\n')) } }, silent=TRUE)"]=], esc)
        local out = vim.fn.system(rc)
        if vim.v.shell_error == 0 and out and out:gsub('%s+','') ~= '' then
          return open_float('R Help: ' .. topic, out, 'markdown')
        end
        -- Fallback to simple help
        local cmd = "R --slave --no-restore -e \"help('" .. esc .. "', try.all.packages=TRUE)\" 2>/dev/null"
        local out2 = vim.fn.system(cmd)
        if vim.v.shell_error == 0 and out2 and out2:gsub('%s+','') ~= '' and not out2:find('No documentation for') then
          return open_float('R Help: ' .. topic, out2, 'markdown')
        end
        -- Try package index if topic equals a package name
        local cmd_pkg = string.format([=[R --slave --no-restore -e "suppressWarnings(suppressMessages({ if('%s' %%in%% rownames(installed.packages())){ utils::help(package='%s') } }))"]=], esc, esc)
        local outp = vim.fn.system(cmd_pkg)
        if vim.v.shell_error == 0 and outp and outp:gsub('%s+','') ~= '' and not outp:find('No documentation for') then
          return open_float('R Package: ' .. topic, outp, 'markdown')
        end
        -- Try help.search as a last resort (show matches list)
        local cmd3 = string.format([=[R --slave --no-restore -e "suppressWarnings(suppressMessages({ hs <- utils::help.search('%s'); if(!is.null(hs) && length(hs$matches)>0){ df <- hs$matches[, c('Topic','Package','Title')]; print(utils::head(df, 50), row.names=FALSE) } }))"]=], esc)
        local out3 = vim.fn.system(cmd3)
        if vim.v.shell_error == 0 and out3 and out3:gsub('%s+','') ~= '' then
          return open_float('R Help Search: ' .. topic, out3, 'markdown')
        end
        return false
      end

      -- SQL/PostGIS helper
      local function sql_doc(word)
        local func = (word or ''):match('^%s*([%w_%%%*]+)') or ''
        if func == '' then return nil end
        local title = 'SQL: ' .. func
        -- PostGIS + PostgreSQL functions
        local spatial_funcs = {
          -- === CONSTRUCCIÓN DE GEOMETRÍAS ===
          st_geomfromtext = 'Crea geometría desde WKT: ST_GeomFromText(\'POINT(1 2)\', 4326)',
          st_geomfromwkb = 'Crea geometría desde WKB binario.',
          st_geomfromgeojson = 'Crea geometría desde GeoJSON.',
          st_point = 'Crea POINT: ST_Point(x, y) o ST_Point(x, y, srid)',
          st_makepoint = 'Crea punto 2D/3D/4D: ST_MakePoint(x, y [,z] [,m])',
          st_makeline = 'Crea LINESTRING desde array de puntos.',
          st_makepolygon = 'Crea POLYGON desde LINESTRING exterior [+ holes].',
          st_polygon = 'Crea polígono desde LINESTRING.',
          st_setsrid = 'Asigna SRID: ST_SetSRID(geom, 4326)',
          
          -- === CONVERSIÓN Y EXPORT ===
          st_astext = 'Convierte a WKT: ST_AsText(geom)',
          st_asewkt = 'Convierte a EWKT (con SRID): ST_AsEWKT(geom)',
          st_asbinary = 'Convierte a WKB binario.',
          st_asgeojson = 'Convierte a GeoJSON: ST_AsGeoJSON(geom [,precision])',
          st_asgml = 'Convierte a GML (Geography Markup Language).',
          st_askml = 'Convierte a KML (Google Earth).',
          st_assvg = 'Convierte a SVG path.',
          st_ashexewkb = 'Convierte a Hex-encoded EWKB.',
          
          -- === TRANSFORMACIONES ===
          st_transform = 'Transforma SRID: ST_Transform(geom, target_srid)',
          st_buffer = 'Buffer: ST_Buffer(geom, distance [,segments])',
          st_simplify = 'Simplifica: ST_Simplify(geom, tolerance)',
          st_simplifypreservetopology = 'Simplifica preservando topología.',
          st_snaptogrid = 'Ajusta a grilla: ST_SnapToGrid(geom, size)',
          st_scale = 'Escala geometría: ST_Scale(geom, xfactor, yfactor)',
          st_translate = 'Traslada: ST_Translate(geom, deltax, deltay)',
          st_rotate = 'Rota: ST_Rotate(geom, angle [,origin])',
          st_affine = 'Transformación afín completa.',
          
          -- === ANÁLISIS ESPACIAL ===
          st_area = 'Área: ST_Area(geom) - usar geography para precisión',
          st_length = 'Longitud: ST_Length(geom)',
          st_perimeter = 'Perímetro de polígono.',
          st_distance = 'Distancia mínima: ST_Distance(geom1, geom2)',
          st_dwithin = 'Dentro de distancia: ST_DWithin(geom1, geom2, distance)',
          st_azimuth = 'Azimut entre dos puntos (radianes).',
          
          -- === PREDICADOS ESPACIALES ===
          st_intersects = 'Se intersecan: ST_Intersects(geom1, geom2)',
          st_contains = 'Contiene: ST_Contains(geom1, geom2)',
          st_within = 'Está dentro: ST_Within(geom1, geom2)',
          st_covers = 'Cubre: ST_Covers(geom1, geom2)',
          st_coveredby = 'Está cubierto por: ST_CoveredBy(geom1, geom2)',
          st_overlaps = 'Se sobrelapan: ST_Overlaps(geom1, geom2)',
          st_touches = 'Se tocan: ST_Touches(geom1, geom2)',
          st_disjoint = 'Son disjuntos: ST_Disjoint(geom1, geom2)',
          st_equals = 'Son iguales: ST_Equals(geom1, geom2)',
          st_crosses = 'Se cruzan: ST_Crosses(geom1, geom2)',
          
          -- === OPERACIONES GEOMÉTRICAS ===
          st_intersection = 'Intersección: ST_Intersection(geom1, geom2)',
          st_union = 'Unión: ST_Union(geom1, geom2)',
          st_difference = 'Diferencia: ST_Difference(geom1, geom2)',
          st_symdifference = 'Diferencia simétrica: ST_SymDifference(geom1, geom2)',
          st_clip = 'Recorta geometría con bbox.',
          st_split = 'Divide geometría con línea.',
          
          -- === AGREGACIONES ===
          st_collect = 'Colecciona: ST_Collect(geom_array)',
          st_union_agg = 'Unión agregada: ST_Union(geom) en GROUP BY',
          st_convexhull = 'Envolvente convexa: ST_ConvexHull(geom)',
          st_centroid = 'Centroide: ST_Centroid(geom)',
          st_envelope = 'Bbox como polígono: ST_Envelope(geom)',
          st_extent = 'Bbox agregado: ST_Extent(geom) en GROUP BY',
          
          -- === DESCOMPOSICIÓN ===
          st_dump = 'Explota Multi*: ST_Dump(geom) -> (geom, path)',
          st_dumppoints = 'Extrae todos los puntos.',
          st_dumprings = 'Extrae rings de polígono.',
          st_boundary = 'Frontera topológica.',
          st_exteriorring = 'Ring exterior de polígono.',
          st_interiorringn = 'Ring interior N de polígono.',
          st_geometryn = 'Geometría N de colección.',
          st_pointn = 'Punto N de linestring.',
          st_startpoint = 'Primer punto: ST_StartPoint(linestring)',
          st_endpoint = 'Último punto: ST_EndPoint(linestring)',
          
          -- === COORDENADAS ===
          st_x = 'Coordenada X: ST_X(point)',
          st_y = 'Coordenada Y: ST_Y(point)',
          st_z = 'Coordenada Z: ST_Z(point)',
          st_m = 'Coordenada M: ST_M(point)',
          st_srid = 'SRID: ST_SRID(geom)',
          
          -- === VALIDACIÓN ===
          st_isvalid = 'Es válida: ST_IsValid(geom)',
          st_isvalidreason = 'Razón de invalidez: ST_IsValidReason(geom)',
          st_makevalid = 'Corrige geometría: ST_MakeValid(geom)',
          st_issimple = 'Es simple: ST_IsSimple(geom)',
          st_isclosed = 'Es cerrada: ST_IsClosed(linestring)',
          st_isring = 'Es ring: ST_IsRing(linestring)',
          st_isempty = 'Está vacía: ST_IsEmpty(geom)',
          
          -- === INFORMACIÓN ===
          st_geometrytype = 'Tipo: ST_GeometryType(geom) -> "POINT"',
          st_dimension = 'Dimensión topológica: 0=punto, 1=línea, 2=área',
          st_coordinatedimension = 'Dimensión coordenadas: 2D, 3D, 4D',
          st_npoints = 'Número de puntos.',
          st_nrings = 'Número de rings en polígono.',
          st_numgeometries = 'Número de geometrías en colección.',
          
          -- === CLUSTERING ===
          st_clusterkmeans = 'K-Means clustering: ST_ClusterKMeans(geom, k)',
          st_clusterdbscan = 'DBSCAN clustering: ST_ClusterDBSCAN(geom, eps, minpts)',
          
          -- === POSTGRESQL ESTÁNDAR ===
          array_agg = 'Agrega valores en array: array_agg(column)',
          string_agg = 'Concatena strings: string_agg(column, separator)',
          jsonb_agg = 'Agrega en JSONB: jsonb_agg(column)',
          row_number = 'Número de fila: row_number() OVER (ORDER BY ...)',
          rank = 'Ranking: rank() OVER (ORDER BY ...)',
          dense_rank = 'Ranking denso: dense_rank() OVER (ORDER BY ...)',
          lag = 'Valor anterior: lag(column [,offset] [,default]) OVER (...)',
          lead = 'Valor siguiente: lead(column [,offset] [,default]) OVER (...)',
          first_value = 'Primer valor en ventana.',
          last_value = 'Último valor en ventana.',
          generate_series = 'Serie numérica: generate_series(start, stop [,step])',
          unnest = 'Expande array: unnest(array_column)',
          coalesce = 'Primer no-nulo: coalesce(val1, val2, ...)',
          nullif = 'NULL si iguales: nullif(val1, val2)',
          greatest = 'Máximo: greatest(val1, val2, ...)',
          least = 'Mínimo: least(val1, val2, ...)',
          case_when = 'Condicional: CASE WHEN ... THEN ... ELSE ... END',
        }
        local lfunc = func:lower()
        local content = {}
        local hint = spatial_funcs[lfunc]
        if hint then
          content[#content + 1] = hint
        end
        -- Intentar introspección con psql si está disponible y hay conexión
        if vim.fn.executable('psql') == 1 then
          local like = false
          local pattern = lfunc
          if pattern:find('%%') or func:find('%*') then
            like = true
            pattern = pattern:gsub('%*', '%%')
          end
          local cond
          if like then
            cond = string.format("p.proname ILIKE '%s'", pattern)
          else
            cond = string.format("lower(p.proname)=lower('%s')", pattern)
          end
          local sql = string.format([[SELECT n.nspname, p.proname, pg_get_function_arguments(p.oid) AS args,
              COALESCE((SELECT description FROM pg_description d WHERE d.objoid=p.oid LIMIT 1),'') AS descr
            FROM pg_proc p JOIN pg_namespace n ON p.pronamespace=n.oid
            WHERE %s AND n.nspname IN ('public','postgis')
            ORDER BY p.proname
            LIMIT 50;]], cond)
          local cmd = string.format("timeout 1s psql -XAt -F '|' -c %s 2>/dev/null", vim.fn.shellescape(sql))
          local out = vim.fn.system(cmd)
          if vim.v.shell_error == 0 and out and out ~= '' then
            local rows = vim.split(out, '\n', { trimempty = true })
            if #rows > 0 then
              content[#content + 1] = ''
              content[#content + 1] = 'Firmas encontradas:'
              for _, r in ipairs(rows) do
                -- Expect: schema|name|args|descr
                local parts = vim.split(r, '|', { plain = true })
                if #parts >= 3 then
                  local schema, name, args = parts[1], parts[2], parts[3]
                  local descr = parts[4] or ''
                  content[#content + 1] = string.format('- %s.%s(%s)', schema, name, args)
                  if descr ~= '' then content[#content + 1] = string.format('  %s', descr) end
                else
                  -- Fallback: raw line
                  content[#content + 1] = '- ' .. r
                end
              end
            end
          end
        end
        if #content == 0 then return nil end
        return title, content, 'markdown'
      end

      -- No standalone provider fallback (manual-only via hover_fallback)

      local function hover_fallback()
        local ft = vim.bo.filetype
        local word = vim.fn.expand("<cword>")
        if not word or word == "" then return false end

        if ft == "quarto" or ft == "qmd" then
          local lang = quarto_chunk_lang() or ''
          if lang == 'python' then
            ft = 'python'
          elseif lang == 'r' then
            ft = 'r'
          elseif lang == 'sql' then
            ft = 'sql'
          elseif lang == 'lua' then
            ft = 'lua'
          elseif lang == 'rust' then
            ft = 'rust'
          end
        end

        if ft == "python" then
          -- Prefer local Treesitter docs for fast, local info
          local t1, c1, s1 = py_ts_doc(); if t1 then return open_float(t1, c1, s1) end
          local dotted = get_dotted_symbol_at() or word
          if vim.fn.executable("python3") == 1 then
            local safe = dotted:gsub("'", "\\'")
            local pydoc_cmd = "timeout 2s python3 -c \"import pydoc, sys; sys.stdout.write(pydoc.render_doc('" .. safe .. "'))\" 2>/dev/null"
            local out = vim.fn.system(pydoc_cmd)
            if vim.v.shell_error == 0 and out and out:gsub("%s+", "") ~= "" and not out:lower():find("no python documentation found", 1, true) then
              return open_float("Python pydoc: " .. dotted, out, "markdown")
            end
          end
        elseif ft == "r" then
          if r_help(word) then return true end
        elseif ft == "lua" then
          local t, c, s = lua_ts_doc(); if t then return open_float(t, c, s) end
        elseif ft == "rust" then
          local t, c, s = rust_ts_doc(); if t then return open_float(t, c, s) end
        elseif ft == "sql" then
          local t, c, s = sql_doc(word); if t then return open_float(t, c, s) end
        end
        return false
      end

      -- Expose fallback for test script compatibility
      _G.enhanced_hover_fallback = hover_fallback

      -- Enhanced LSP hover with special handling for Lua
      local function enhanced_lsp_hover(ft, timeout)
        local bufnr = vim.api.nvim_get_current_buf()
        local clients = vim.lsp.get_clients({ bufnr = bufnr })
        
        -- For Lua files, ONLY use lua_ls and give it priority
        if ft == "lua" then
          local lua_ls_client = nil
          for _, c in ipairs(clients) do
            if c.name == "lua_ls" and c.supports_method("textDocument/hover") then
              lua_ls_client = c
              break
            end
          end
          
          if not lua_ls_client then
            return false
          end
          
          local enc = lua_ls_client.offset_encoding or "utf-16"
          local params = vim.lsp.util.make_position_params(0, enc)
          local results = vim.lsp.buf_request_sync(bufnr, "textDocument/hover", params, timeout or 1000) -- Increased timeout for lua_ls
          
          if results then
            for client_id, res in pairs(results) do
              local result = res and res.result
              if result and result.contents then
                local md_lines = vim.lsp.util.convert_input_to_markdown_lines(result.contents)
                md_lines = vim.lsp.util.trim_empty_lines(md_lines)
                if md_lines and #md_lines > 0 then
                  -- Enhanced lua_ls formatting for better readability
                  for i, line in ipairs(md_lines) do
                    if not line:match("^```") then
                      -- Clean up lua_ls markdown formatting
                      md_lines[i] = line:gsub("^%*%*(.-)%*%*$", "### %1")
                                       :gsub("^`([^`]*)`$", "**%1**")
                                       :gsub("^@", "**@") -- Make annotations bold
                                       :gsub("@param", "**@param**")
                                       :gsub("@return", "**@return**")
                                       :gsub("@type", "**@type**")
                                       :gsub("@field", "**@field**")
                    end
                  end
                  
                  local cols = vim.o.columns
                  local lines_total = vim.o.lines
                  local width = math.max(40, math.min(120, math.floor(cols * 0.9)))
                  local height = math.max(10, math.min(30, math.floor(lines_total * 0.6)))
                  vim.lsp.util.open_floating_preview(md_lines, "markdown", {
                    border = "rounded",
                    max_width = width,
                    max_height = height,
                    focusable = true,
                    close_events = { "CursorMoved", "CursorMovedI", "BufHidden", "BufLeave" },
                    zindex = 100,
                    title = " lua_ls Documentation ",
                    title_pos = "center"
                  })
                  return true
                end
              end
            end
          end
          return false
        end
        
        -- For non-Lua files, use original logic
        local preferred_clients = {
          rust = "rust_analyzer",
          -- Híbrido Python: hover solo de pyright (ruff no aporta hover)
          python = { "pyright" },
          typescript = { "tsserver", "typescript-tools" },
          javascript = { "tsserver", "typescript-tools" },
        }
        
        local target_client
        local enc = "utf-16"
        
        for _, c in ipairs(clients) do
          -- Skip otter client (slow/empty in Quarto)
          if c.name ~= 'otter' and c.supports_method and c.supports_method("textDocument/hover") then
            enc = c.offset_encoding or enc
            local pref = preferred_clients[ft]
            if type(pref) == "string" then
              if c.name == pref then target_client = c; break end
            elseif type(pref) == "table" then
              for _, p in ipairs(pref) do
                if c.name == p then target_client = c; break end
              end
              if target_client then break end
            end
            if not target_client then target_client = c end
          end
        end
        
        if not target_client then return false end
        
        local params = vim.lsp.util.make_position_params(0, enc)
        local results = vim.lsp.buf_request_sync(bufnr, "textDocument/hover", params, timeout or 500)
        
        if results then
          for _, res in pairs(results) do
            local result = res and res.result
            if result and result.contents then
              local md_lines = vim.lsp.util.convert_input_to_markdown_lines(result.contents)
              md_lines = vim.lsp.util.trim_empty_lines(md_lines)
              if md_lines and #md_lines > 0 then
                -- Post-processing for other languages
                if target_client.name == "rust_analyzer" then
                  for i, line in ipairs(md_lines) do
                    if not line:match("^```") then
                      md_lines[i] = line:gsub("^%*%*(.*)%*%*", "### %1")
                                       :gsub("%*%*([^%*]-)%*%*", "**%1**")
                    end
                  end
                end
                
                local cols2 = vim.o.columns
                local lines2 = vim.o.lines
                local width2 = math.max(40, math.min(120, math.floor(cols2 * 0.85)))
                local height2 = math.max(10, math.min(28, math.floor(lines2 * 0.55)))
                vim.lsp.util.open_floating_preview(md_lines, "markdown", {
                  border = "rounded",
                  max_width = width2,
                  max_height = height2,
                  focusable = true,
                  close_events = { "CursorMoved", "CursorMovedI", "BufHidden", "BufLeave" },
                  zindex = 100
                })
                return true
              end
            end
          end
        end
        return false
      end
      
      -- Composite hover: prefer fast local docs; avoid otter in Quarto
      local function composite_hover()
        local buf = vim.api.nvim_get_current_buf()
        local ft = vim.bo[buf].filetype

        -- Determine effective language inside Quarto chunks
        local eff = ft
        if ft == 'quarto' or ft == 'qmd' then
          eff = quarto_chunk_lang(buf, vim.api.nvim_win_get_cursor(0)[1]) or ft
        end

        local function try_lang_fallback(lang)
          if not lang then return false end
          if lang == 'python' then
            -- local def/doc then pydoc then TS
            local t0,c0,s0 = py_local_def(nil, nil, vim.fn.expand('<cword>'))
            if t0 then open_float(t0, c0, s0); return true end
            local dotted = get_dotted_symbol_at() or vim.fn.expand('<cword>')
            if vim.fn.executable('python3') == 1 and dotted and dotted ~= '' then
              local safe = dotted:gsub("'", "\\'")
              local pydoc_cmd = "timeout 2s python3 -c \"import pydoc, sys; sys.stdout.write(pydoc.render_doc('" .. safe .. "'))\" 2>/dev/null"
              local out = vim.fn.system(pydoc_cmd)
              if vim.v.shell_error == 0 and out and out:gsub('%s+','') ~= '' and not out:lower():find('no python documentation found', 1, true) then
                open_float('Python pydoc: ' .. dotted, out, 'markdown'); return true
              end
            end
            local t1,c1,s1 = py_ts_doc(); if t1 then open_float(t1,c1,s1); return true end
            return false
          elseif lang == 'lua' then
            -- immediate: current line
            local curline = (vim.api.nvim_get_current_line() or ''):gsub('^%s+','')
            local name = curline:match('^local%s+function%s+([%w_%.:]+)%s*%(') or curline:match('^function%s+([%w_%.:]+)%s*%(') or curline:match('^([%w_%.:]+)%s*=%s*function%s*%(')
            if name then
              local row0 = vim.api.nvim_win_get_cursor(0)[1]
              local docs0 = {}
              for i = row0-1, math.max(1,row0-12), -1 do
                local prev = (vim.api.nvim_buf_get_lines(0, i-1, i, false)[1] or '')
              if prev:match('^%s*%-%-') then
                local cleaned = prev:gsub('^%s*%-%-+%s?','')
                table.insert(docs0, 1, cleaned)
              else break end
              end
              local content0 = {}
              if #docs0 > 0 then for _,d in ipairs(docs0) do table.insert(content0, d) end; table.insert(content0, '') end
              table.insert(content0, '```lua')
              table.insert(content0, curline)
              table.insert(content0, '```')
              open_float(name, content0, 'markdown'); return true
            end
            -- TS-based
            local t,c,s = lua_ts_doc(); if t then open_float(t,c,s); return true end
            -- regex fallback scanning above
            local row = vim.api.nvim_win_get_cursor(0)[1]
            local lines = vim.api.nvim_buf_get_lines(0, math.max(0,row-80), row, false)
            for i = #lines, 1, -1 do
              local l = (lines[i] or ''):gsub('^%s+','')
              local nm = l:match('^local%s+function%s+([%w_%.:]+)%s*%(') or l:match('^function%s+([%w_%.:]+)%s*%(') or l:match('^([%w_%.:]+)%s*=%s*function%s*%(')
              if nm then
                local docs = {}
                for j = i-1, math.max(1,i-12), -1 do
                  local prev = lines[j] or ''
                  if prev:match('^%s*%-%-') then
                    local cleaned = prev:gsub('^%s*%-%-+%s?','')
                    table.insert(docs, 1, cleaned)
                  else break end
                end
                local content = {}
                if #docs > 0 then for _,d in ipairs(docs) do table.insert(content, d) end; table.insert(content, '') end
                table.insert(content, '```lua')
                table.insert(content, l)
                table.insert(content, '```')
                open_float(nm, content, 'markdown'); return true
              end
            end
            return false
          elseif lang == 'rust' then
            local t,c,s = rust_ts_doc(); if t then open_float(t,c,s); return true end
            -- 0) immediate: current line signature (render as markdown with rust block)
            local curline = vim.api.nvim_get_current_line() or ''
            if curline:match('^%s*[%w_%s()%[%]:#=!<>,&*]*%s*fn%s+[%w_]+%s*%(') then
              local nm = curline:match('fn%s+([%w_]+)') or 'function'
              local content0 = {}
              -- collect immediate docs above
              local row0 = vim.api.nvim_win_get_cursor(0)[1]
              local docs0 = {}
              for i = row0-1, math.max(1,row0-12), -1 do
                local prev = (vim.api.nvim_buf_get_lines(0, i-1, i, false)[1] or '')
                if prev:match('^%s*///') then
                  local cleaned = prev:gsub('^%s*///%s?','')
                  table.insert(docs0, 1, cleaned)
                elseif prev:match('^%s*#%[') or prev:match('^%s*$') then
                else break end
              end
              if #docs0 > 0 then for _,d in ipairs(docs0) do table.insert(content0, d) end; table.insert(content0, '') end
              table.insert(content0, '```rust')
              local trimmed = curline:gsub('%s+$','')
              table.insert(content0, trimmed)
              table.insert(content0, '```')
              open_float('Rust fn ' .. nm, content0, 'markdown'); return true
            end
            -- robust regex fallback: scan far above and by symbol name
            local total = vim.api.nvim_buf_line_count(0)
            local row = vim.api.nvim_win_get_cursor(0)[1]
            local start = math.max(1, row - 300)
            local lines = vim.api.nvim_buf_get_lines(0, start - 1, row, false)
            local function show_sig_at(idx)
              local l = (lines[idx] or '')
              local content = {}
              local docs = {}
              for j = idx-1, math.max(1, idx-12), -1 do
                local prev = lines[j] or ''
                if prev:match('^%s*///') then
                  local cleaned = prev:gsub('^%s*///%s?','')
                  table.insert(docs, 1, cleaned)
                elseif prev:match('^%s*#%[') then -- attribute line; continue
                elseif prev:match('^%s*$') then -- blank; continue
                else break end
              end
              if #docs > 0 then for _,d in ipairs(docs) do table.insert(content, d) end; table.insert(content, '') end
              local nm = l:match('fn%s+([%w_]+)') or 'function'
              table.insert(content, '```rust')
              local trimmedl = l:gsub('%s+$','')
              table.insert(content, trimmedl)
              table.insert(content, '```')
              open_float('Rust fn ' .. nm, content, 'markdown')
            end
            -- 1) nearest fn above within window
            for i = #lines, 1, -1 do
              local l = (lines[i] or '')
              if l:match('^%s*[%w_%s()%[%]:#=!<>,&*]*%s*fn%s+[%w_]+%s*%(') then
                show_sig_at(i); return true
              end
            end
            -- 2) search entire buffer above by cword symbol
            local sym = vim.fn.expand('<cword>')
            if sym and sym ~= '' then
              for i = row, 1, -1 do
                local l = (vim.api.nvim_buf_get_lines(0, i-1, i, false)[1] or '')
                if l:match('^%s*[%w_%s()%[%]:#=!<>,&*]*%s*fn%s+' .. sym .. '%s*%(') then
                  local view_start = math.max(1, i - 12)
                  lines = vim.api.nvim_buf_get_lines(0, view_start - 1, i, false)
                  show_sig_at(#lines); return true
                end
              end
            end
            return false
          elseif lang == 'sql' then
            local t,c,s = sql_doc(vim.fn.expand('<cword>')); if t then open_float(t,c,s); return true end
            return false
          elseif lang == 'r' then
            local w = vim.fn.expand('<cword>'); if w and w ~= '' then return r_help(w) end
            return false
          elseif lang == 'typst' then
            -- Prefer LSP hover; if none, capture a meaningful Typst context block
            if enhanced_lsp_hover('typst', 600) then return true end
            local row = vim.api.nvim_win_get_cursor(0)[1]
            local total = vim.api.nvim_buf_line_count(0)
            local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
            -- 1) Capture doc comments (// ...) directly above
            local docs = {}
            for i = row-1, math.max(1,row-12), -1 do
              local prev = lines[i] or ''
              if prev:match('^%s*//') then
                local cleaned = prev:gsub('^%s*//%s?','')
                table.insert(docs, 1, cleaned)
              else
                break
              end
            end
            -- 2) Capture a compact code block around cursor (until blank-line separators)
            local function is_blank(s) return (s or ''):match('^%s*$') ~= nil end
            local start_i, stop_i = row, row
            -- go up until blank line or file start
            for i = row-1, 1, -1 do
              local l = lines[i] or ''
              if is_blank(l) then break end
              start_i = i
              -- If we hit a directive start, stop expanding further (keep block focused)
              if l:match('^%s*#%s*(set|let|show|import|include)') then break end
            end
            -- go down until blank line or file end
            for i = row+1, total do
              local l = lines[i] or ''
              if is_blank(l) then break end
              stop_i = i
              if l:match('^%s*#%s*(set|let|show|import|include)') then break end
            end
            local block = vim.list_slice(lines, start_i, stop_i)

            -- 2b) If inside a directive with a block { ... }, expand to balance braces
            local function find_brace_block(si, ei)
              local open_found = false
              local depth = 0
              local start_line = si
              local end_line = ei
              for i = si, total do
                local l = lines[i] or ''
                -- detect first opening
                if not open_found then
                  if l:find('{') then
                    open_found = true
                    start_line = si
                  end
                end
                if open_found then
                  -- count braces (naive but effective)
                  local opens = select(2, (l:gsub('{','')))
                  local closes = select(2, (l:gsub('}','')))
                  depth = depth + opens - closes
                  if depth <= 0 then
                    end_line = i
                    break
                  end
                end
                -- stop if we hit a new directive without finding a block
                if (i > si) and (l:match('^%s*#%s*(set|let|show|import|include)')) and not open_found then
                  break
                end
              end
              if open_found and end_line >= start_line then
                return vim.list_slice(lines, si, end_line)
              else
                return vim.list_slice(lines, si, ei)
              end
            end
            -- If the current or starting line looks like a directive, try to balance
            if (lines[start_i] or ''):match('^%s*#%s*(set|let|show)') then
              block = find_brace_block(start_i, stop_i)
            end
            -- 3) Title heuristics
            local title = 'Typst Context'
            for _, l in ipairs(block) do
              if l:match('^%s*#%s*set') then title = 'Typst #set'; break end
              if l:match('^%s*#%s*let') then title = 'Typst #let (macro)'; break end
              if l:match('^%s*#%s*show') then title = 'Typst #show'; break end
            end
            -- 4) Extract references inside block (cite/ref) and try to preview bib entries
            local cites, refs = {}, {}
            local function split_keys(s)
              local out = {}
              for key in tostring(s):gmatch('"([^"]+)"') do table.insert(out, key) end
              if #out == 0 then -- try unquoted
                for key in tostring(s):gmatch('([%w_%-%./]+)') do table.insert(out, key) end
              end
              return out
            end
            for _, l in ipairs(block) do
              for inside in l:gmatch('#?cite%s*%(([^)]*)%)') do
                for _, k in ipairs(split_keys(inside)) do table.insert(cites, k) end
              end
              for inside in l:gmatch('#?ref%s*%(([^)]*)%)') do
                for _, k in ipairs(split_keys(inside)) do table.insert(refs, k) end
              end
            end
            -- Try to locate bibliography file in the document (#set bibliography("path"))
            local function detect_bibfile()
              for i = 1, total do
                local l = lines[i] or ''
                local p = l:match('bibliography%s*%(%s*"([^"]+)"') or l:match('#%s*set%s+bibliography%s*%(%s*"([^"]+)"')
                if p then
                  if not p:match('^%s*/') and not p:match('^%a:') then
                    local dir = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ':h')
                    p = dir .. '/' .. p
                  end
                  return p
                end
              end
              return nil
            end
            local function parse_bib_titles(bib, keys)
              local info = {}
              if not bib or #keys == 0 then return info end
              local fh = io.open(bib, 'r')
              if not fh then return info end
              local content = fh:read('*a') or ''
              fh:close()
              for _, k in ipairs(keys) do
                local pat = '@[%w]+%s*{%s*' .. k:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])','%%%1') .. '%s*,(.-)}'
                local entry = content:match(pat)
                if entry then
                  local title = entry:match('title%s*=%s*[%{%"](.-)[%}%"]') or 'no title'
                  local author = entry:match('author%s*=%s*[%{%"](.-)[%}%"]') or 'no author'
                  title = title:gsub('[\n\r]+',' ')
                  author = author:gsub('[\n\r]+',' ')
                  info[k] = string.format('%s — %s', title, author)
                end
              end
              return info
            end
            local bibfile = detect_bibfile()
            local bibinfo = parse_bib_titles(bibfile, cites)
            -- 5) Render
            local content = {}
            if #docs > 0 then for _,d in ipairs(docs) do table.insert(content, d) end; table.insert(content, '') end
            if #cites > 0 then
              local summary = {}
              for _, k in ipairs(cites) do
                local meta = bibinfo[k]
                if meta then table.insert(summary, '@'..k..' ('..meta..')') else table.insert(summary, '@'..k) end
              end
              table.insert(content, ('Citations: ' .. table.concat(summary, ', ')))
              table.insert(content, '')
            end
            if #refs > 0 then table.insert(content, ('Refs: ' .. table.concat(refs, ', '))); table.insert(content, '') end
            table.insert(content, '```typst')
            for _, l in ipairs(block) do table.insert(content, l) end
            table.insert(content, '```')
            open_float(title, content, 'markdown'); return true
          end
          return false
        end

        -- If Quarto, skip otter/hover.nvim entirely; use fast local fallback then LSP
        if ft == 'quarto' or ft == 'qmd' then
          if try_lang_fallback(eff) then return end
          if enhanced_lsp_hover(eff, 250) then return end
          -- Final fallback manual with heuristics
          hover_fallback(); return
        end

        -- Non-Quarto: for Rust, Lua, and SQL, prefer LSP first, then fallback
        if eff == 'rust' or eff == 'lua' or eff == 'sql' then
          if enhanced_lsp_hover(eff, 500) then return end
          if try_lang_fallback(eff) then return end
        else
          -- For other languages, prefer fast local fallback first
          if try_lang_fallback(eff) then return end
          if enhanced_lsp_hover(eff, 300) then return end
        end

        -- As last resort, try hover.nvim; if useless, close and fallback
        local wins_before = list_float_wins()
        local H = require('hover')
        if type(H.open) == 'function' then H.open() else H.hover() end
        vim.defer_fn(function()
          local neww = diff_new_float(wins_before)
          if neww and is_win_meaningful(neww) then return end
          if neww and vim.api.nvim_win_is_valid(neww) then pcall(vim.api.nvim_win_close, neww, true) end
          hover_fallback()
        end, 120)
      end

      -- Mappings K / gK (simple)
      -- Mapear K al proveedor LSP directo, como se solicitó
      vim.keymap.set("n", "K", function() require("hover").hover() end, { desc = "Hover (LSP)", silent = true, noremap = true, nowait = true })
      vim.keymap.set("n", "gK", function()
        local H = require('hover')
        if type(H.enter) == 'function' then H.enter() elseif type(H.hover_select) == 'function' then H.hover_select() else composite_hover() end
      end, { desc = "Hover (select provider)", silent = true, noremap = true, nowait = true })
      -- Direct man page for word under cursor
      vim.keymap.set('n', '<leader>vM', function()
        local w = vim.fn.expand('<cword>')
        if w and w ~= '' then pcall(vim.cmd, 'Man ' .. w) end
      end, { desc = 'Open man page (cword)', silent = true, noremap = true })
      -- Optional source switchers if available
      vim.keymap.set('n', '<C-p>', function()
        local H = require('hover')
        if type(H.hover_switch) == 'function' then H.hover_switch('previous') end
      end, { desc = 'hover.nvim (previous source)', silent = true, noremap = true, nowait = true })
      vim.keymap.set('n', '<C-n>', function()
        local H = require('hover')
        if type(H.hover_switch) == 'function' then H.hover_switch('next') end
      end, { desc = 'hover.nvim (next source)', silent = true, noremap = true, nowait = true })

      -- Keep keywordprg from hijacking K; enforce per-buffer mapping
      local grp = vim.api.nvim_create_augroup("HoverNvim", { clear = true })
      vim.api.nvim_create_autocmd({ "BufEnter", "FileType" }, {
        group = grp,
        callback = function(args)
          local b = args.buf or 0
          if vim.api.nvim_buf_is_valid(b) then
            vim.bo[b].keywordprg = ""
            vim.keymap.set("n", "K", composite_hover, { buffer = b, desc = "Hover (LSP, fallback)", silent = true, noremap = true, nowait = true })
          end
        end,
      })
      vim.api.nvim_create_autocmd("LspAttach", {
        group = grp,
        callback = function(args)
          local b = args.buf
          if b and vim.api.nvim_buf_is_valid(b) then
            vim.keymap.set("n", "K", composite_hover, { buffer = b, desc = "Hover (LSP, fallback)", silent = true, noremap = true, nowait = true })
          end
        end,
      })
      vim.api.nvim_create_autocmd("User", {
        pattern = "VeryLazy",
        group = grp,
        callback = function()
          vim.keymap.set("n", "K", composite_hover, { desc = "Hover (LSP, fallback)", silent = true, noremap = true, nowait = true })
        end,
      })
    end,
  },
  {
    "R-nvim/R.nvim",
    optional = true,
    opts = function(_, opts)
      opts = opts or {}
      opts.hook = opts.hook or {}
      local original = opts.hook.on_filetype
      opts.hook.on_filetype = function()
        if original then pcall(original) end
        -- Ensure K maps to hover.nvim in R buffers and avoid :help hijack
        vim.bo.keywordprg = ""
        vim.keymap.set("n", "K", function()
          local before = (function()
            local n = 0
            for _, w in ipairs(vim.api.nvim_list_wins()) do
              local c = vim.api.nvim_win_get_config(w)
              if c and c.relative and c.relative ~= "" then n = n + 1 end
            end
            return n
          end)()
          require("hover").hover()
          vim.defer_fn(function()
            local after = (function()
              local n = 0
              for _, w in ipairs(vim.api.nvim_list_wins()) do
                local c = vim.api.nvim_win_get_config(w)
                if c and c.relative and c.relative ~= "" then n = n + 1 end
              end
              return n
            end)()
            if after <= before then hover_fallback() end
          end, 300)
        end, { buffer = true, silent = true, noremap = true, nowait = true, desc = "Hover (R)" })
      end
      return opts
    end,
  },
}
