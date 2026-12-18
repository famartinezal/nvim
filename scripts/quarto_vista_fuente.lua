-- Enriquecimiento local de la vista HTML de Quarto con posiciones de origen para Neovim.
-- Neovim manda las rutas con %XX en lo que no es ASCII (ver documentos.lua): os.getenv en
-- Windows no devuelve UTF-8 y el io.open de Quarto fallaba con carpetas con tilde.
local function decodificar(ruta)
  return ruta and (ruta:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
local archivo = decodificar(os.getenv("NVIM_SOURCE_PREVIEW_FILE"))
local ruta_js = decodificar(os.getenv("NVIM_SOURCE_PREVIEW_JS"))
local puerto = os.getenv("NVIM_SOURCE_PREVIEW_PORT")
local token = os.getenv("NVIM_SOURCE_PREVIEW_TOKEN")

local function leer(ruta)
  if not ruta or ruta == "" then return nil end
  local f = io.open(ruta, "rb")
  if not f then return nil end
  local texto = f:read("*a")
  f:close()
  return texto
end

local lineas = {}
local fuente = leer(archivo) or ""
for linea in (fuente .. "\n"):gmatch("(.-)\n") do
  lineas[#lineas + 1] = linea:gsub("\r$", "")
end
local cursor = 1

local function partes(texto)
  local r = {}
  for linea in (texto .. "\n"):gmatch("(.-)\n") do
    r[#r + 1] = linea:gsub("\r$", "")
  end
  return r
end

local function normalizar(texto)
  texto = texto:gsub("!%[([^%]]*)%]%([^)]*%)", "%1")
  texto = texto:gsub("%[([^%]]+)%]%([^)]*%)", "%1")
  texto = texto:gsub("%[([^%]]+)%]%[[^%]]*%]", "%1")
  local tick = string.char(96)
  texto = texto:gsub(tick .. "([^" .. tick .. "]*)" .. tick, "%1")
  texto = texto:gsub("<[^>]->", "")
  return texto:lower():gsub("[%s%p]", "")
end

local function buscar_codigo(texto)
  local objetivo = partes(texto)
  while #objetivo > 0 and objetivo[1]:match("^%s*$") do table.remove(objetivo, 1) end
  while #objetivo > 0 and objetivo[#objetivo]:match("^%s*$") do table.remove(objetivo) end
  if #objetivo == 0 then return nil end
  for inicio = cursor, #lineas - #objetivo + 1 do
    local igual = true
    for i, linea in ipairs(objetivo) do
      if lineas[inicio + i - 1]:gsub("%s+$", ""):gsub("^%s+", "") ~= linea:gsub("%s+$", ""):gsub("^%s+", "") then
        igual = false
        break
      end
    end
    if igual then
      cursor = inicio + #objetivo
      return inicio
    end
  end
  for inicio = 1, math.min(cursor - 1, #lineas - #objetivo + 1) do
    local igual = true
    for i, linea in ipairs(objetivo) do
      if lineas[inicio + i - 1]:gsub("%s+$", ""):gsub("^%s+", "") ~= linea:gsub("%s+$", ""):gsub("^%s+", "") then
        igual = false
        break
      end
    end
    if igual then return inicio end
  end
end

local function primera_linea(inicio, final)
  for linea = inicio, final do
    if normalizar(lineas[linea]) ~= "" then return linea end
  end
  return inicio
end

local function buscar_texto(texto)
  local objetivo = normalizar(texto)
  if objetivo == "" then return nil end
  for inicio = cursor, #lineas do
    local unido = ""
    for final = inicio, math.min(inicio + 30, #lineas) do
      unido = unido .. normalizar(lineas[final])
      if unido:find(objetivo, 1, true) then
        cursor = final + 1
        return primera_linea(inicio, final)
      end
      if #unido > #objetivo * 2 then break end
      if final > inicio and not lineas[final]:find("%S") and #unido > 0 then break end
    end
  end
  for inicio = 1, math.min(cursor - 1, #lineas) do
    local unido = ""
    for final = inicio, math.min(inicio + 30, #lineas) do
      unido = unido .. normalizar(lineas[final])
      if unido:find(objetivo, 1, true) then return primera_linea(inicio, final) end
      if #unido > #objetivo * 2 then break end
      if final > inicio and not lineas[final]:find("%S") and #unido > 0 then break end
    end
  end
end

local function marcar(elemento, linea)
  if not linea then return nil end
  if elemento.t == "Header" or elemento.t == "CodeBlock" then
    elemento.attr.attributes["data-nvim-line"] = tostring(linea)
    return elemento
  end
  return pandoc.Div({ elemento }, pandoc.Attr("", { "nvim-source" }, { ["data-nvim-line"] = tostring(linea) }))
end

local function cargar_script()
  if not puerto or not token or not ruta_js then return nil end
  local js = leer(ruta_js)
  if not js then return nil end
  js = js:gsub("__NVIM_PORT__", puerto):gsub("__NVIM_TOKEN__", token)
  return "<script>\n" .. js .. "\n</script>"
end

function Pandoc(documento)
  if FORMAT:match("html") then
    local script = cargar_script()
    if script then
      documento.blocks:insert(#documento.blocks + 1, pandoc.RawBlock("html", script))
    end
  end
  return documento
end

function Header(elemento)
  -- Con number-sections, Quarto ya metió el número («4 Conceptos…») cuando corre este
  -- filtro, y ese número no está en el .qmd: con él ningún título numerado se encontraba.
  local sin_numero = elemento.content:filter(function(e)
    return not (e.t == "Span" and e.classes:includes("header-section-number"))
  end)
  return marcar(elemento, buscar_texto(pandoc.utils.stringify(sin_numero)))
end

function CodeBlock(elemento)
  return marcar(elemento, buscar_codigo(elemento.text))
end

function Para(elemento)
  return marcar(elemento, buscar_texto(pandoc.utils.stringify(elemento.content)))
end

function Plain(elemento)
  return marcar(elemento, buscar_texto(pandoc.utils.stringify(elemento.content)))
end
