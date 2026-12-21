// Formatea SQL de PostgreSQL/PostGIS y DuckDB: lee la entrada estándar y escribe el resultado.
//   node formatear_sql.mjs <carpeta de sql-formatter> [archivo]
// Lo usa conform (lua/plugins/formatting.lua). Usa el sql-formatter que instala Mason y agrega:
//   - Elige el dialecto: «-- dialecto: duckdb» (o postgresql) en las primeras líneas, o por el contenido.
//   - ST_Area(geom) sin espacio antes del paréntesis (sql-formatter no conoce las funciones espaciales).
//   - Las órdenes de psql (\set, \i, \d…) se dejan como están; sql-formatter fallaba con ellas.
//   - Si el resultado difiere del original en algo más que espacios y mayúsculas, no se usa.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const [, , paquete, archivo = ""] = process.argv;
const entrada = readFileSync(0, "utf8");
const bom = entrada.startsWith("\uFEFF") ? "\uFEFF" : "";
const sql = entrada.slice(bom.length).replace(/\r\n/g, "\n");
const salir = (texto) => process.stdout.write(bom + texto);

// Cadenas, identificadores entre comillas, $cuerpos$ y comentarios: ahí dentro no se busca nada
const PROTEGIDO = /\$([A-Za-z_]\w*)?\$[\s\S]*?\$\1\$|\b[eE]'(?:\\[\s\S]|''|[^'\\])*'|'(?:''|[^'])*'|"(?:""|[^"])*"|--[^\n]*|\/\*[\s\S]*?\*\//g;
const solo_codigo = sql.replace(PROTEGIDO, " ");

function dialecto() {
  const dicho = sql.split("\n", 10).join("\n").match(/^--\s*(?:dialecto|dialect)\s*[:=]\s*(\w+)/im);
  if (dicho) return /duck/i.test(dicho[1]) ? "duckdb" : "postgresql";
  if (/\.(duckdb|ddb)(\.sql)?$/i.test(archivo)) return "duckdb";
  const duck =
    /\b(read_(parquet|csv|csv_auto|json|json_auto|ndjson|blob|text|xlsx)|parquet_(scan|metadata|schema)|st_read|st_area_spheroid|list_(transform|filter|aggregate|value)|struct_pack|union_by_name|hive_partitioning)\s*(\(|=)|\b(install|load)\s+\w+\s*;|\bqualify\b|\bsummarize\b|\basof\s+(left\s+)?join\b|\b(group|order)\s+by\s+all\b|\*\s*(exclude|replace)\b|(^|;)\s*attach\s|(^|;)\s*(un)?pivot\s|(^|;)\s*from\s/i;
  if (duck.test(solo_codigo)) return "duckdb";
  return /\b(from|join)\s+'[^']+\.(parquet|csv|tsv|json|ndjson|xlsx|gz|zst)'/i.test(sql) ? "duckdb" : "postgresql";
}

// Un volcado de pg_dump con datos (COPY … FROM stdin) no es código para formatear
if (/^\s*copy\s[^;]*\sfrom\s+stdin\b/im.test(solo_codigo) || !sql.trim()) {
  salir(entrada.slice(bom.length));
  process.exit(0);
}

const base = join(paquete, "dist", "esm");
const { formatDialect } = await import(pathToFileURL(join(base, "index.js")));
const dialectos = await import(pathToFileURL(join(base, "index.js")));

const espaciales = [...new Set(solo_codigo.match(/\b(?:st|postgis|h3|rt|pgr)_\w+(?=\s*\()/gi) ?? [])].map((f) => f.toUpperCase());

// Las órdenes de psql pasan como comentarios y luego vuelven a su sitio
const MARCA = "--@psql@";
const en_codigo = sql.replace(PROTEGIDO, (t) => t.replace(/[^\n]/g, "x")).split("\n");
const preparado = sql.split("\n").map((l, i) => (/^\s*\\/.test(en_codigo[i]) ? MARCA + l.trim() : l)).join("\n");

function formatear(nombre) {
  const d = dialectos[nombre];
  const t = d.tokenizerOptions;
  return formatDialect(preparado, {
    dialect: { ...d, tokenizerOptions: { ...t, reservedFunctionNames: [...t.reservedFunctionNames, ...espaciales] } },
    tabWidth: 2, keywordCase: "upper", linesBetweenQueries: 1, expressionWidth: 80,
  });
}

const elegido = dialecto();
let salida, fallo;
for (const n of [elegido, elegido === "duckdb" ? "postgresql" : "duckdb"]) {
  try {
    salida = formatear(n);
    break;
  } catch (e) {
    fallo ??= `${n}: ${String(e.message).split("\n")[0]}`;
  }
}
if (salida === undefined) {
  console.error(`No se pudo leer el SQL (${fallo}). El archivo quedó igual.`);
  process.exit(1);
}

// Lo protegido debe quedar idéntico, y el resto igual salvo espacios y mayúsculas
const huella = (s) => {
  const fijos = [];
  const resto = s.replace(PROTEGIDO, (t) => {
    fijos.push(t.startsWith("--") || t.startsWith("/*") ? t.replace(/\s+/g, "") : t);
    return "\u0001";
  });
  return JSON.stringify([fijos, resto.replace(/\s+/g, "").toLowerCase()]);
};
if (huella(preparado) !== huella(salida)) {
  console.error("El formateador cambiaba algo más que los espacios: el archivo quedó igual.");
  process.exit(1);
}
salir(salida.replace(new RegExp(`^[ \\t]*${MARCA}`, "gm"), "").trimEnd() + "\n");
