# Opciones de radian, la consola de R con menú de sugerencias. La abre lua/config/consola.lua
# con --profile, así que no se leen otros perfiles de radian.
options(
  radian.complete_while_typing = TRUE, # el menú aparece mientras escribo, como en Positron
  radian.completion_timeout = 0.15,
  radian.auto_match = TRUE,            # cierra paréntesis y comillas
  radian.insert_new_line = FALSE,      # sin línea vacía entre resultados
  radian.color_scheme = "native",      # colores del tema de la terminal
  radian.editing_mode = "emacs",
  radian.highlight_matching_bracket = TRUE
)
