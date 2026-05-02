# 🚀 Guía Completa: OpenCode en Neovim

## 📋 ¿Qué es OpenCode?

**OpenCode** es tu asistente de IA inteligente que revoluciona el desarrollo al integrarse perfectamente en Neovim. Es como tener un programador experto a tu lado que:

- 🧠 **Comprende tu código**: Analiza contexto completo del proyecto
- 🔧 **Edita archivos directamente**: Modifica código en tiempo real
- 🌊 **Conversación natural**: Chat fluido con acceso total a tu código
- ⚡ **Auto-actualización**: Ve cambios inmediatamente en tu editor
- 🎯 **Contexto inteligente**: Entiende git, diagnósticos, selecciones

---

## 🎯 Configuración e Instalación

### 1. Instalación del CLI

```bash
# Instalar opencode globalmente - ✅ Necesita terminal bash/fish abierta
npm install -g @sst/opencode

# Verificar instalación - ✅ Necesita terminal bash/fish abierta
opencode --version
```

### 2. Primer Uso

```bash
# 1. En terminal (fuera de nvim) - ✅ Necesita terminal bash/fish abierta
cd tu-proyecto
opencode

# 2. En Neovim - Abrir terminal integrado
<leader>it   # Activa OpenCode dentro de Neovim - ❌ No necesita terminal previa
```

---

## 🔧 Terminal: ¿Cuándo Necesitas Terminal Abierta ANTES de Usar el Comando?

### 📱 COMANDOS POR CATEGORÍA: ¿NECESITAS TERMINAL ABIERTA?

#### ✅ **ABREN TERMINAL AUTOMÁTICAMENTE (Sin Terminal Previa)**

| **Comando**  | **Función**            | **¿Abre Terminal?**              | **¿Terminal Previa Necesaria?** |
| ------------ | ---------------------- | -------------------------------- | ------------------------------- |
| `<leader>it` | **Abrir OpenCode TUI** | ✅ Abre terminal automáticamente | ❌ No necesita terminal previa  |
| `<leader>ia` | **Ask About**          | ✅ Abre terminal automáticamente | ❌ No necesita terminal previa  |
| `<leader>ie` | **Explain**            | ✅ Abre terminal automáticamente | ❌ No necesita terminal previa  |
| `<leader>ir` | **Review**             | ✅ Abre terminal automáticamente | ❌ No necesita terminal previa  |
| `<leader>iR` | **Refactor**           | ✅ Abre terminal automáticamente | ❌ No necesita terminal previa  |
| `<leader>id` | **Debug**              | ✅ Abre terminal automáticamente | ❌ No necesita terminal previa  |
| `<leader>in` | **New Session**        | ✅ Abre terminal automáticamente | ❌ No necesita terminal previa  |
| `<leader>iH` | **Share Session**      | ✅ Interactúa con TUI existente  | ❌ No necesita terminal previa  |
| `<leader>iI` | **Interrupt Session**  | ✅ Interactúa con TUI existente  | ❌ No necesita terminal previa  |
| `<leader>iC` | **Cycle Agent**        | ✅ Interactúa con TUI existente  | ❌ No necesita terminal previa  |
| `<leader>iS` | **Select Prompt**      | ✅ Abre menú integrado (`select`) | ❌ No necesita terminal previa  |
| `<leader>ig` | **Git Review**         | ✅ Abre terminal automáticamente | ❌ No necesita terminal previa  |

#### 🛠️ **REQUIEREN TERMINAL SEPARADA (Con Terminal Previa)**

| **Comando**                       | **¿Por qué?**                       | **Solución**                | **¿Terminal Previa Necesaria?** |
| --------------------------------- | ----------------------------------- | --------------------------- | ------------------------------- |
| `git status`, `git commit`        | OpenCode no ejecuta comandos git    | Terminal bash/fish separada | ✅ Necesita terminal bash/fish  |
| `npm install`, `npm run build`    | OpenCode no maneja package managers | Terminal bash/fish separada | ✅ Necesita terminal bash/fish  |
| `python script.py`, `R CMD check` | Ejecutar archivos completos         | Terminal bash/fish separada | ✅ Necesita terminal bash/fish  |
| `make`, `cargo build`, `go run`   | Compilación de proyectos            | Terminal bash/fish separada | ✅ Necesita terminal bash/fish  |
| `docker run`, `kubectl apply`     | Comandos de infraestructura         | Terminal bash/fish separada | ✅ Necesita terminal bash/fish  |
| `pytest`, `rspec`, `jest`         | Suites de testing completas         | Terminal bash/fish separada | ✅ Necesita terminal bash/fish  |

#### ⚡ **OPENCODE PUEDE HACER SIN TERMINAL ADICIONAL (Funciones Integradas)**

| **Función**                         | **¿Terminal Previa Necesaria?** | **Descripción**                              |
| ----------------------------------- | ------------------------------- | -------------------------------------------- |
| Editar archivos directamente        | ❌ No necesita terminal previa  | Usa `/editor archivo.ext` dentro de OpenCode |
| Explicar código y sugerir cambios   | ❌ No necesita terminal previa  | Usa `<leader>ie` o comandos @                |
| Refactorizar código automáticamente | ❌ No necesita terminal previa  | Usa `<leader>iR`                             |
| Analizar errores y diagnósticos     | ❌ No necesita terminal previa  | Usa `<leader>id` y `@diagnostics`            |
| Generar código nuevo                | ❌ No necesita terminal previa  | Conversación directa en OpenCode TUI         |

---

## 🔄 Gestión Eficiente de Sesiones OpenCode

### 🎯 **Flujo de Trabajo Optimizado en Neovim**

OpenCode mantiene sesiones persistentes que puedes abrir, cerrar y continuar de manera eficiente sin perder el contexto de tu conversación.

#### 🚀 **Método 1: Sesión Única Persistente (Recomendado)**

```bash
# Inicio del día
1. <leader>it                    # Abrir OpenCode (crea/continúa sesión)
2. Trabajar con OpenCode         # Hacer preguntas, editar código, etc.
3. <C-c> <C-x> q                # Cerrar interfaz TUI (sesión sigue activa)
4. Continuar programando en Neovim
5. <leader>it                    # Reabrir interfaz (misma sesión)
6. Continuar conversación        # Todo el historial está disponible
```

#### 🔧 **Método 2: Múltiples Sesiones por Proyecto**

```bash
# Para proyectos diferentes
1. <leader>in                    # Nueva sesión específica
2. Trabajar en proyecto A        # OpenCode aprende el contexto
3. <C-c> <C-x> q                # Cerrar TUI
4. Cambiar a proyecto B (diferente directorio)
5. <leader>in                    # Nueva sesión para proyecto B
6. <leader>it                    # Alternar entre sesiones existentes
```

### 📋 **Comandos de Gestión de Sesiones**

| **Comando**     | **Función**                    | **Cuándo Usar**                  |
| --------------- | ------------------------------ | -------------------------------- |
| `<leader>it`    | **Abrir/Continuar sesión**     | Reabrir sesión existente         |
| `<leader>in`    | **Nueva sesión**               | Empezar conversación nueva       |
| `<leader>iH`    | **Compartir sesión**           | Generar enlace/estado compartido |
| `<leader>iI`    | **Interrumpir sesión**         | Cortar respuesta en curso        |
| `<leader>iC`    | **Cambiar agente**             | Rotar entre modelos configurados |
| `<C-c> <C-x> q` | **Cerrar TUI (sesión activa)** | Cerrar interfaz, mantener sesión |
| `<C-x> h`       | **Ver ayuda**                  | Recordar comandos disponibles    |

### 🎨 **Workflows Específicos por Situación**

#### 🔬 **Para Desarrollo Largo (Sesión de Horas)**

```bash
# Mañana
<leader>it                       # Abrir sesión del día anterior
"Recuérdame en qué estábamos trabajando ayer"
Mouse scroll hacia arriba        # Revisar conversación anterior
Continuar desarrollo             # OpenCode recuerda todo el contexto

# Durante el día (múltiples veces)
<C-c> <C-x> q                   # Cerrar cuando no necesites IA
<leader>it                       # Reabrir cuando necesites ayuda
"Siguiendo con @buffer, ahora necesito..."

# Final del día
<C-c> <C-x> q                   # Cerrar TUI (sesión se mantiene para mañana)
```

#### 🚀 **Para Múltiples Proyectos**

```bash
# Proyecto 1
cd ~/proyecto-web
<leader>in                       # Nueva sesión para web
"Ayúdame con esta app React"
<C-c> <C-x> q                   # Cerrar TUI

# Proyecto 2
cd ~/proyecto-datos
<leader>in                       # Nueva sesión para datos
"Necesito análisis estadístico"
<C-c> <C-x> q                   # Cerrar TUI

# Alternar entre proyectos
cd ~/proyecto-web
<leader>it                       # Continuar sesión web
cd ~/proyecto-datos
<leader>it                       # Continuar sesión datos
```

#### 🎯 **Para Tareas Específicas Cortas**

```bash
# Tarea rápida
<leader>ie                       # Explicar función específica
Leer explicación                 # OpenCode explica código
<C-c> <C-x> q                   # Cerrar inmediatamente

# Otra tarea rápida 30 min después
<leader>ir                       # Revisar código
<C-c> <C-x> q                   # Cerrar cuando termine

# Tarea más larga
<leader>it                       # Abrir para conversación larga
"Basándote en las explicaciones anteriores, refactoriza..."
```

### 🔧 **Persistencia de Sesiones**

#### ✅ **Lo que se Mantiene Entre Sesiones:**

- **Historial completo** de conversación
- **Contexto del proyecto** y archivos analizados
- **Preferencias** y configuraciones
- **Comandos @** usados anteriormente
- **Estilo de código** aprendido

#### 🎯 **Ventajas del Flujo Persistente:**

- **No pierdes contexto** al cerrar/abrir
- **OpenCode recuerda** tu estilo y preferencias
- **Conversación continua** durante días/semanas
- **Eficiencia máxima** sin reexplicar contexto

### 💡 **Consejos para Máxima Eficiencia**

#### 🚀 **Inicio de Sesión de Trabajo:**

```bash
# Al empezar el día
<leader>it
"Buenos días! ¿En qué proyecto estábamos trabajando?"
Mouse scroll hacia arriba        # Revisar trabajo de ayer
"Continuemos con..."
```

#### 🔄 **Durante el Desarrollo:**

```bash
# Uso intermitente
<leader>it                       # Solo cuando necesites IA
Hacer pregunta específica        # Usar @cursor, @selection, etc.
<C-c> <C-x> q                   # Cerrar para enfocar en código
... programar sin interrupciones ...
<leader>it                       # Reabrir cuando necesites ayuda
"Siguiendo con lo anterior..."
```

#### 🎯 **Cambio de Contexto:**

```bash
# Cuando cambies de tarea/archivo
<leader>it
"Ahora voy a trabajar en @buffer"
/editor nuevo-archivo.js
"Aplica el mismo patrón que discutimos para el anterior"
```

### 📱 **Integración con Tmux Sessions**

```bash
# Session tmux para proyecto
tmux new-session -s mi-proyecto
<leader>it                       # OpenCode en pane
<C-c> <C-x> q                   # Cerrar OpenCode TUI
# ... trabajar en otros panes ...
<leader>it                       # Reabrir en el mismo pane
```

### 🎉 **Beneficios del Flujo Optimizado**

- **⚡ Rapidez**: Abrir/cerrar instantáneo
- **🧠 Memoria**: OpenCode recuerda todo
- **🔄 Continuidad**: Conversaciones de días/semanas
- **🎯 Foco**: Cerrar cuando no necesites, abrir cuando sí
- **🚀 Productividad**: Sin perder tiempo reexplicando contexto

### 💡 **Mejores Prácticas para Sesiones Largas**

#### 🌅 **Al Empezar una Nueva Sesión de Trabajo**

```bash
<leader>it
"Hola! Recuérdame en qué proyecto estábamos trabajando"
"¿Cuáles fueron los últimos cambios que hicimos?"
Mouse scroll hacia arriba # Revisar historial si es necesario
```

#### 🔄 **Para Mantener Contexto Durante el Día**

```bash
# Antes de cerrar OpenCode por un rato largo
"Voy a seguir programando en @buffer, te aviso si necesito algo"
<C-c> <C-x> q

# Al reabrir después de tiempo
<leader>it
"Siguiendo con @buffer, ahora necesito..."
# OpenCode recuerda exactamente dónde estabas
```

#### 📅 **Para Proyectos de Múltiples Días**

```bash
# Final del día
"Mañana seguiremos con este análisis de @buffer"
<C-c> <C-x> q

# Día siguiente
<leader>it
"Buenos días! ¿Continuamos con el análisis de ayer?"
# OpenCode mantiene todo el contexto del día anterior
```

#### 🎯 **Para Cambios de Contexto Claros**

```bash
# Cambio de archivo/tarea
<leader>it
"Terminé con el anterior, ahora trabajo en @buffer"
/editor nuevo-archivo.py
"Aplica el mismo patrón que vimos en el archivo anterior"
```

### 🚀 **Estrategias Avanzadas de Sesión**

#### 📁 **Sesiones por Tipo de Trabajo**

```bash
# Sesión para desarrollo frontend
cd ~/mi-app-web
<leader>in # Nueva sesión
"Esta sesión es para desarrollo React/CSS"

# Sesión para análisis de datos
cd ~/mi-analisis
<leader>in # Nueva sesión diferente
"Esta sesión es para análisis estadístico en R"

# Sesión para DevOps/configuración
cd ~/mi-infraestructura
<leader>in # Nueva sesión diferente
"Esta sesión es para Docker y deployment"
```

#### 🕐 **Gestión de Tiempo con OpenCode**

```bash
# Sesión de trabajo enfocado (2-3 horas)
<leader>it
"Vamos a trabajar enfocado en @project por las próximas 2 horas"
# ... trabajo intenso con múltiples abrir/cerrar ...
<C-c> <C-x> q # Al final del bloque

# Sesión de revisión/refactoring
<leader>it
"Ahora vamos a revisar y refactorizar el código de hoy"
Mouse scroll hacia arriba # Revisar conversación del día
"Basándote en todo lo que hicimos hoy, sugiere mejoras"
```

---

## 🎮 Comandos Principales

### 🎯 **Comandos que Abren Terminal Automáticamente (Sin Terminal Previa)**

```bash
<leader>it    # Abrir OpenCode TUI - ❌ No necesita terminal previa
<leader>ia    # Pregunta sobre cursor/selección - ❌ No necesita terminal previa
<leader>ie    # Explica código bajo cursor - ❌ No necesita terminal previa
<leader>ir    # Revisa código seleccionado - ❌ No necesita terminal previa
<leader>iR    # Refactoriza código - ❌ No necesita terminal previa
<leader>id    # Debug con diagnósticos - ❌ No necesita terminal previa
<leader>in    # Nueva sesión de chat - ❌ No necesita terminal previa
<leader>iH    # Compartir sesión actual - ❌ No necesita terminal previa
<leader>iI    # Interrumpir respuesta en curso (comando CLI) - ❌ No necesita terminal previa
<leader>iC    # Cambiar agente/modelo activo - ❌ No necesita terminal previa
<leader>iS    # Elige prompt predefinido - ❌ No necesita terminal previa
<leader>ig    # Revisa git diff - ❌ No necesita terminal previa
```

> ℹ️ `<leader>iS` usa ahora `require("opencode").select()`, por lo que cualquier prompt añadido a `vim.g.opencode_opts.prompts` aparecerá automáticamente sin mantener listas manuales.

---

## 🧭 Navegación en OpenCode

### 🔧 **Dentro de OpenCode TUI**

```bash
<C-c> <C-x> q # Salir de OpenCode completamente
<C-x> h       # Mostrar ayuda y atajos
Esc           # Interrumpir respuesta actual
<C-c>         # Limpiar campo de entrada
↑/↓           # Navegar historial de comandos
Mouse scroll  # Navegar mensajes hacia arriba/abajo
```

### ✏️ **Comando /editor - Edición Directa de Archivos (Sin Terminal Adicional)**

El comando `/editor` es una función avanzada de OpenCode que te permite editar archivos directamente desde la interfaz de chat. Es especialmente útil cuando necesitas hacer cambios específicos en archivos sin salir de la conversación.

**¿Terminal previa necesaria?** ❌ No - Se ejecuta dentro de OpenCode TUI sin necesidad de terminal adicional.

#### 🎯 **Sintaxis del Comando /editor**

```bash
/editor ruta/al/archivo.ext
```

#### 📝 **Ejemplos Prácticos del Comando /editor**

**Ejemplo 1: Editar archivo de configuración**

```bash
/editor ~/.config/nvim/init.lua
```

Esto abre el archivo de configuración principal de Neovim para edición directa.

**Ejemplo 2: Modificar archivo de proyecto**

```bash
/editor src/main.py
```

Abre el archivo principal de Python de tu proyecto.

**Ejemplo 3: Editar archivo de documentación**

```bash
/editor README.md
```

Permite editar la documentación del proyecto directamente.

#### 🔄 **Flujo de Trabajo con /editor**

1. **Conversa con OpenCode** sobre el cambio que necesitas hacer
2. **Usa `/editor archivo.ext`** para abrir el archivo específico
3. **OpenCode muestra el contenido** del archivo en la conversación
4. **Pide los cambios específicos** que necesitas
5. **OpenCode modifica el archivo** automáticamente
6. **Los cambios se reflejan** inmediatamente en Neovim

#### 💡 **Casos de Uso del Comando /editor**

**Para desarrollo web:**

```bash
/editor package.json
# Luego puedes decir: "Añade la dependencia de React 18"
```

**Para análisis de datos:**

```bash
/editor analysis.R
# Luego puedes decir: "Añade una función para calcular la media móvil"
```

**Para configuración:**

```bash
/editor .gitignore
# Luego puedes decir: "Añade reglas para ignorar archivos de Node.js"
```

**Para documentación:**

```bash
/editor docs/api.md
# Luego puedes decir: "Documenta la nueva función de autenticación"
```

#### 🎨 **Ventajas del Comando /editor**

- **Edición contextual**: OpenCode entiende el contenido del archivo
- **Cambios inteligentes**: Respeta la estructura y estilo del código existente
- **Actualización automática**: Los cambios aparecen inmediatamente en Neovim
- **Historial de cambios**: Puedes ver qué modificaciones se realizaron
- **Integración completa**: Funciona con todos los tipos de archivo

#### 🚀 **Ejemplos Avanzados con /editor**

**Combinando con placeholders:**

```bash
/editor utils/helpers.js
"Añade una función que haga lo mismo que @selection pero más eficiente"
```

**Para refactorización:**

```bash
/editor components/Header.jsx
"Convierte este componente a TypeScript manteniendo toda la funcionalidad"
```

**Para optimización:**

```bash
/editor queries/database.sql
"Optimiza esta consulta para mejor rendimiento en @env"
```

#### 📋 **Consejos para Usar /editor Efectivamente**

1. **Sé específico** con la ruta del archivo
2. **Combina con comandos @** para mayor contexto
3. **Pide cambios concretos** después de abrir el archivo
4. **Revisa los cambios** antes de continuar
5. **Usa para archivos de cualquier tipo** (código, configuración, documentación)

### 📋 **Copiar Texto de OpenCode**

#### 🎯 **Método 1: Mouse**

```bash
1. Usar mouse para seleccionar texto en OpenCode
2. Clic derecho → Copiar
3. Pegar donde necesites
```

#### 🎯 **Método 2: Tmux Copy-Mode**

```bash
1. En OpenCode: <C-a>[ (entrar tmux copy-mode)
2. hjkl para navegar al texto deseado
3. v para seleccionar
4. y para copiar
5. q para salir copy-mode
6. <C-a>] para pegar donde necesites
```

---

## 🧩 Contexto Inteligente

### 🔥 **Placeholders Oficiales**

| **Placeholder** | **Se Reemplaza Con**            | **Ejemplo de Uso**     |
| --------------- | ------------------------------- | ---------------------- |
| `@cursor`       | Posición del cursor             | "Explica @cursor"      |
| `@selection`    | Texto seleccionado              | "Optimiza @selection"  |
| `@buffer`       | Archivo actual completo         | "Revisa @buffer"       |
| `@buffers`      | Todos los archivos abiertos     | "Analiza @buffers"     |
| `@visible`      | Código visible en pantalla      | "Comenta @visible"     |
| `@diagnostics`  | Errores/warnings LSP del buffer | "Arregla @diagnostics" |
| `@diagnostic`   | Error/warning línea actual      | "Debug @diagnostic"    |
| `@diff`         | Cambios git sin guardar         | "Revisa @diff"         |
| `@quickfix`     | Lista de quickfix               | "Analiza @quickfix"    |
| `@grapple`      | Archivos marcados con grapple   | "Revisa @grapple"      |

### ⚡ **Placeholders Personalizados**

| **Placeholder** | **Se Reemplaza Con**               | **Ejemplo de Uso**     |
| --------------- | ---------------------------------- | ---------------------- |
| `@env`          | Entorno de desarrollo detectado    | "Código para @env"     |
| `@project`      | Estructura y archivos del proyecto | "Organiza @project"    |
| `@tmux`         | Contexto sesión tmux actual        | "Setup workflow @tmux" |
| `@bookmarks`    | Archivos importantes/bookmarks     | "Revisa @bookmarks"    |

---

## 🎯 Ejemplos Prácticos

### 📝 **Comandos @ en Terminal TUI**

```bash
# Análisis básico de código
@cursor explica esta función paso a paso
@selection optimiza este código para mejor rendimiento
@buffer revisa todo el archivo buscando bugs

# Debug y diagnósticos
@diagnostics arregla todos los errores de este archivo
@diagnostic explica este error específico y cómo solucionarlo
@diff revisa los cambios que hice y sugiere mejoras

# Desarrollo colaborativo
@visible comenta este código visible para el equipo
@buffers analiza consistencia entre archivos abiertos
@grapple revisa archivos importantes del proyecto

# Contexto de proyecto
@env genera código específico para mi entorno de desarrollo
@project sugiere estructura de carpetas para este tipo de app
@tmux configura workflow ideal para esta sesión
```

### 🚀 **Comandos @ Avanzados**

```bash
# Data Science
@selection crea análisis estadístico completo para @env
@buffer optimiza este documento Quarto para análisis en @tmux
@visible genera visualizaciones profesionales usando @env

# Web Development
@cursor convierte a TypeScript considerando @project
@selection aplica mejores prácticas de React en @env
@diff valida cambios de API para compatibilidad

# DevOps/Infrastructure
@buffer dockeriza esta aplicación para @env
@selection configura CI/CD pipeline para @project
@visible optimiza para deployment en @tmux cluster
```

### 💡 **Combinando /editor con Comandos @**

Puedes combinar el comando `/editor` con los placeholders para hacer ediciones muy específicas:

```bash
# Editar archivo específico con contexto
/editor src/components/Button.jsx
"Aplica las mejores prácticas de @env a este componente"

# Modificar configuración basada en proyecto
/editor tsconfig.json
"Configura TypeScript óptimo para @project"

# Actualizar documentación con contexto actual
/editor README.md
"Documenta las funciones visibles en @buffer"

# Optimizar código con diagnósticos
/editor utils/validation.js
"Corrige los problemas de @diagnostics en este archivo"
```

---

## 🛠️ Casos de Uso Prácticos

### 📝 **Explicar Código Complejo**

```bash
1. Posiciona cursor en la función
2. Presiona <leader>ie (abre terminal automáticamente - ❌ No necesita terminal previa)
3. OpenCode explica: lógica, parámetros, casos edge
4. <C-c> <C-x> q para salir
```

### 🐛 **Debug con Contexto**

```bash
1. Selecciona código problemático
2. Presiona <leader>id (abre terminal automáticamente - ❌ No necesita terminal previa)
3. OpenCode analiza con @diagnostics + @env
4. <C-c> <C-x> q para salir
```

### 🔄 **Refactoring Inteligente**

```bash
1. Selecciona función/clase
2. Presiona <leader>iR (abre terminal automáticamente - ❌ No necesita terminal previa)
3. OpenCode refactoriza manteniendo funcionalidad
4. Auto-actualiza el archivo
5. <C-c> <C-x> q para salir
```

### 📊 **Análisis de Datos**

```bash
1. Selecciona dataset
2. <leader>ia → "Analiza @selection para insights estadísticos en @env" (❌ No necesita terminal previa)
3. OpenCode genera código R específico
4. <C-c> <C-x> q para salir
```

### ✏️ **Edición Directa con /editor**

```bash
1. <leader>it para abrir OpenCode (❌ No necesita terminal previa)
2. /editor analysis.R para abrir archivo específico (❌ Ejecuta dentro de OpenCode)
3. "Añade función para calcular correlaciones en @env"
4. OpenCode modifica el archivo automáticamente
5. <C-c> <C-x> q para salir
```

---

## 🎨 Flujo de Trabajo con Tmux

### 📱 **Configuración Ideal de Pantalla**

```
┌─────────────────┬──────────────────┐
│                 │                  │
│    Neovim       │   R/Python REPL  │
│   (editor)      │   (<leader>cxl)  │
│                 │                  │
├─────────────────┼──────────────────┤
│                 │                  │
│  OpenCode TUI   │  Terminal Bash   │
│ (<leader>it)    │  (git, npm, etc) │
│                 │                  │
└─────────────────┴──────────────────┘
```

### 🔧 **Comandos Tmux Útiles**

```bash
<C-a>h/j/k/l        # Navegación entre panes tmux
<C-a>[              # Entrar copy-mode (para copiar de OpenCode)
<C-a>]              # Pegar desde tmux buffer
<C-a>|              # Split horizontal
<C-a>-              # Split vertical
<Alt-g>             # Popup scratch session
```

---

## 🎓 Casos de Uso Específicos

### 👩‍💻 **Desarrolladora Frontend**

```
"Convert @selection to TypeScript with proper types"
"Optimize @buffer for accessibility standards"
"Review @diff for React best practices"
```

### 🔬 **Científico de Datos**

```
"Clean @selection dataset for analysis in @env"
"Create reproducible analysis for @buffer"
"Validate statistical assumptions in @selection"
```

### 🏗️ **DevOps Engineer**

```
"Convert @selection to Docker compose"
"Review @buffer for security vulnerabilities"
"Optimize @selection for container deployment"
```

### 🎨 **Game Developer**

```
"Optimize @selection for 60fps performance"
"Review @buffer for memory leaks"
"Convert @selection to ECS pattern"
```

---

## 📚 Referencia Rápida

### 🎮 **Comandos Principales (Terminal Automática - Sin Terminal Previa)**

```bash
<leader>it    # Abrir/continuar sesión OpenCode - ❌ No necesita terminal previa
<leader>ia    # Preguntar sobre cursor/selección - ❌ No necesita terminal previa
<leader>ie    # Explicar código - ❌ No necesita terminal previa
<leader>ir    # Revisar código - ❌ No necesita terminal previa
<leader>iR    # Refactorizar código - ❌ No necesita terminal previa
<leader>id    # Debug con diagnósticos - ❌ No necesita terminal previa
<leader>in    # Nueva sesión específica - ❌ No necesita terminal previa
<leader>iH    # Compartir sesión actual - ❌ No necesita terminal previa
<leader>iI    # Interrumpir respuesta en curso - ❌ No necesita terminal previa
<leader>iC    # Cambiar agente/modelo - ❌ No necesita terminal previa
<leader>iS    # Seleccionar prompt - ❌ No necesita terminal previa
<leader>ig    # Revisar git diff - ❌ No necesita terminal previa
```

> ℹ️ El selector de prompts (`<leader>iS`) usa `opencode.select()`, así que nuevas plantillas definidas en `vim.g.opencode_opts.prompts` aparecen automáticamente.

### 🧭 **Navegación OpenCode TUI (Dentro de Terminal OpenCode)**

```bash
<C-c> <C-x> q # Cerrar TUI (sesión se mantiene) - ❌ No necesita terminal adicional
<C-x> h       # Mostrar ayuda y atajos - ❌ No necesita terminal adicional
Esc           # Interrumpir respuesta actual - ❌ No necesita terminal adicional
<C-c>         # Limpiar input - ❌ No necesita terminal adicional
↑/↓           # Historial comandos (persiste entre sesiones) - ❌ No necesita terminal adicional
Mouse scroll  # Navegar mensajes hacia arriba - ❌ No necesita terminal adicional
/editor       # Editar archivos directamente - ❌ No necesita terminal adicional
```

### 📋 **Copiar/Pegar**

```bash
# Método Mouse
Mouse select + clic derecho

# Método Tmux copy-mode
<C-a>[        # Entrar copy-mode
hjkl          # Navegar
v             # Seleccionar
y             # Copiar
q             # Salir
<C-a>]        # Pegar
```

---

## 🚀 Workflow Recomendado

### 🎯 **Flujo de Trabajo Diario Optimizado**

```bash
# 🌅 Inicio del día
<leader>it                              # Continuar sesión de ayer
"¿En qué estábamos trabajando?"         # OpenCode recuerda todo
Mouse scroll hacia arriba               # Revisar conversación anterior

# 💻 Durante el desarrollo (repetir según necesidad)
<leader>it                              # Abrir cuando necesites IA
Usar comandos @ con contexto            # @cursor, @selection, @buffer, etc.
/editor archivo.js                      # Editar archivos específicos
<C-c> <C-x> q                          # Cerrar para enfocar en código

# 🔄 Cambio de tarea/archivo
<leader>it                              # Reabrir (misma sesión)
"Ahora trabajando en @buffer..."        # Cambiar contexto
Continuar conversación                  # OpenCode adapta al nuevo contexto

# 🌙 Final del día
<C-c> <C-x> q                          # Cerrar TUI (sesión se guarda automáticamente)
```

### 🎯 **Flujo de Trabajo por Proyecto**

```bash
# Proyecto A
cd ~/proyecto-frontend
<leader>in                              # Nueva sesión específica
"Desarrollo React para este proyecto"
<C-c> <C-x> q                          # Cerrar cuando no necesites

# Proyecto B
cd ~/proyecto-backend
<leader>in                              # Nueva sesión específica
"API Node.js para este proyecto"
<C-c> <C-x> q                          # Cerrar cuando no necesites

# Alternar entre proyectos manteniendo contexto
cd ~/proyecto-frontend
<leader>it                              # Continuar sesión React
cd ~/proyecto-backend
<leader>it                              # Continuar sesión Node.js
```

### 🔧 **Integración con Tu Setup**

- **Terminal OpenCode** en pane dedicado tmux
- **Auto-detección** de entorno de desarrollo
- **Notificaciones** elegantes integradas
- **Sincronización** perfecta con workflow tmux
- **Sesiones persistentes** que sobreviven reinicios
- **Contexto compartido** entre todas las herramientas

---

## 🎉 ¡Listo para Crear!

OpenCode transforma tu Neovim en una máquina de desarrollo con IA. Combina:

- 🧠 **Inteligencia artificial** contextual
- ⚡ **Velocidad** de edición directa
- 🔄 **Flujo natural** de conversación
- 🛠️ **Herramientas** integradas con tu setup

**¡Empieza ahora mismo con cualquier `<leader>i*` y pregunta lo que necesites!** 🚀

---

_Esta guía contiene únicamente información verificada que funciona en tu sistema Ubuntu + tmux + Neovim._
