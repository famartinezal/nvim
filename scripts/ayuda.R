# Escribe la ayuda de R de un tema como texto. Lo usa la tecla K en Neovim:
#   Rscript scripts/ayuda.R lm
tema <- commandArgs(trailingOnly = TRUE)[1]
if (is.na(tema) || !nzchar(tema)) quit(status = 1)

h <- utils::help((tema))
if (length(h) == 0) h <- utils::help((tema), try.all.packages = TRUE)

if (length(h) > 0) {
  rd <- utils:::.getHelpFile(as.character(h)[1])
  tools::Rd2txt(rd, options = list(underline_titles = FALSE))
} else if (nzchar(system.file(package = tema))) {
  d <- utils::packageDescription(tema)
  cat(d$Package, d$Version, "\n\n", d$Title, "\n\n", d$Description, "\n", sep = " ")
} else {
  quit(status = 1)
}
