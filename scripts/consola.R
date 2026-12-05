# Se carga al abrir la consola de R desde Neovim (variable R_PROFILE). Define nv(), que
# ejecuta el código enviado mostrando cada instrucción y su resultado.
local({
  # R_PROFILE reemplaza al perfil del equipo: se carga aquí, y se quita la variable
  # para que no la hereden otros procesos de R
  if (nzchar(Sys.getenv("R_PROFILE"))) {
    equipo <- file.path(R.home("etc"), "Rprofile.site")
    if (file.exists(equipo)) sys.source(equipo, envir = globalenv())
    Sys.unsetenv("R_PROFILE")
  }
  options(show.error.locations = TRUE)

  nv <- function(nombre) {
    f <- if (file.exists(nombre)) nombre else file.path(Sys.getenv("NV_CONSOLA"), paste0(nombre, ".R"))
    l <- readLines(f, encoding = "UTF-8", warn = FALSE)
    archivo <- basename(sub("^# ", "", l[1]))
    linea <- as.integer(sub("^# ", "", l[2]))
    # Las líneas vacías del comienzo hacen que los errores digan la línea del documento
    texto <- c(rep("", linea - 1L), l[-(1:2)])
    codigo <- parse(text = texto, srcfile = srcfilecopy(archivo, texto), keep.source = TRUE)
    source(exprs = codigo, echo = TRUE, spaced = FALSE, max.deparse.length = Inf, local = globalenv())
    invisible()
  }
  # Pasa a la carpeta del documento
  nv_ir <- function() setwd(Sys.getenv("NV_CARPETA"))

  if ("nvim" %in% search()) detach("nvim", character.only = TRUE)
  e <- attach(NULL, name = "nvim")
  assign("nv", nv, envir = e)
  assign("nv_ir", nv_ir, envir = e)
})
