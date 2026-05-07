# Tutorial de DAP: El Debugger de Neovim Explicado para Todos

## 🤔 ¿Qué es DAP?

**DAP** = **D**ebug **A**dapter **P**rotocol

Es como tener un **detective dentro de tu código** que te ayuda a encontrar errores (bugs) mientras tu programa está corriendo.

---

## 🎯 ¿Para qué sirve?

Imagina que estás cocinando y tu receta sale mal. En vez de tirar todo y empezar de nuevo, DAP te permite:

1. **Pausar la cocina** en cualquier momento (poner breakpoints)
2. **Ver los ingredientes** que tienes en cada paso (inspeccionar variables)
3. **Avanzar paso a paso** en la receta (ejecutar línea por línea)
4. **Cambiar ingredientes en vivo** para ver qué pasa (modificar valores)

---

## 🔍 Conceptos Básicos (Con Ejemplos Cotidianos)

### 1️⃣ **Breakpoint** (Punto de Parada)

**¿Qué es?** Una "pausa" que pones en tu código.

**Analogía:** Como poner una alarma en tu celular.

```python
def sumar(a, b):
    # ← Pones un breakpoint aquí
    resultado = a + b
    return resultado

sumar(5, 3)  # El programa se detendrá en la línea de arriba
```

**En Neovim:** Presionas `<leader>db` (debug breakpoint) en la línea donde quieres pausar.

---

### 2️⃣ **Step Over** (Paso Adelante)

**¿Qué es?** Ejecuta la siguiente línea y se detiene.

**Analogía:** Como ver una película con el botón de "siguiente capítulo".

**En Neovim:** `<leader>dO` (debug step Over)

---

### 3️⃣ **Step Into** (Entrar en Función)

**¿Qué es?** Si la siguiente línea llama a otra función, entra **dentro** de ella.

**Analogía:** Como hacer zoom en Google Maps para ver más detalles.

**Ejemplo:**

```python
def multiplicar(x, y):
    return x * y

def calcular():
    total = multiplicar(5, 3)  # ← Si haces "Step Into" aquí...
    # ...entrarás a la función multiplicar()
```

**En Neovim:** `<leader>di` (debug step Into)

---

### 4️⃣ **Step Out** (Salir de Función)

**¿Qué es?** Termina la función actual y regresa al lugar que la llamó.

**Analogía:** Como salir de un edificio después de buscar algo dentro.

**En Neovim:** `<leader>do` (debug step Out)

---

### 5️⃣ **Continue** (Continuar)

**¿Qué es?** Sigue ejecutando el programa hasta el siguiente breakpoint.

**Analogía:** Como darle "play" después de pausar un video.

**En Neovim:** `<leader>dc` (debug continue)

---

### 6️⃣ **Variables Watch** (Inspeccionar Variables)

**¿Qué es?** Ver el valor actual de tus variables mientras el programa está pausado.

**Analogía:** Como abrir el refrigerador para ver qué ingredientes tienes.

**Ejemplo:**

```python
nombre = "Juan"
edad = 25
# ← Breakpoint aquí
# Puedes ver que nombre = "Juan" y edad = 25
```

**En Neovim:** `<leader>dw` (debug widgets) abre un panel flotante.

---

## 🎮 Flujo de Trabajo Típico con DAP

### Escenario: Tu código suma mal dos números

```python
def sumar_con_descuento(precio, descuento):
    total = precio - descuento
    impuesto = total * 0.15
    final = total + impuesto
    return final

# Resultado esperado: $100 - $10 = $90 + impuesto
resultado = sumar_con_descuento(100, 10)
print(resultado)  # Sale mal, ¿por qué?
```

### Pasos con DAP:

1. **Poner breakpoint** en la línea 2 (`total = precio - descuento`)
   - Presionas: `<leader>db`

2. **Ejecutar el programa con debugger**
   - Presionas: `<leader>dc` (continue)

3. **Inspeccionar variables** cuando se detiene
   - Presionas: `<leader>dw`
   - Ves: `precio = 100`, `descuento = 10`

4. **Avanzar línea por línea**
   - Presionas: `<leader>dO` (step over)
   - Ves cómo cambia `total`, luego `impuesto`, luego `final`

5. **Encontrar el error**
   - Descubres que el descuento debería ser suma, no resta

---

## 🔑 Keymaps Principales de DAP en tu Configuración

| Atajo         | Acción                        | Uso Común                |
| ------------- | ----------------------------- | ------------------------ |
| `<leader>db`  | Toggle **B**reakpoint         | Pausar aquí              |
| `<leader>dc`  | **C**ontinue                  | Seguir corriendo         |
| `<leader>di`  | Step **I**nto                 | Entrar en función        |
| `<leader>dO`  | Step **O**ver                 | Siguiente línea          |
| `<leader>do`  | Step **o**ut                  | Salir de función         |
| `<leader>dt`  | **T**erminate                 | Detener debugging        |
| `<leader>dw`  | **W**idgets                   | Ver variables            |
| `<leader>dr`  | REPL toggle                   | Consola interactiva      |
| `<leader>dPt` | Python: Debug **t**est method | Debuggear test de Python |
| `<leader>dPc` | Python: Debug test **c**lass  | Debuggear clase de tests |

---

## 🤷 ¿Cuándo USAR DAP?

### ✅ **ÚSALO cuando:**

- Tu código da resultados incorrectos y no sabes por qué
- Necesitas ver cómo cambian los valores paso a paso
- Tienes un bucle infinito y quieres saber dónde se traba
- Quieres aprender cómo funciona código complejo

### ❌ **NO lo necesitas si:**

- Solo escribes scripts simples (5-10 líneas)
- Usas `print()` para debuggear y te funciona bien
- Tu código es tan simple que entiendes todo mentalmente
- No programas con frecuencia

---

## 🎓 Ejemplo Práctico: Debug de Python

### Código con error:

```python
def calcular_promedio(numeros):
    suma = 0
    for num in numeros:
        suma = suma + num
    promedio = suma / len(numeros)  # ← Error: ¿Y si numeros está vacío?
    return promedio

resultado = calcular_promedio([])  # Crash!
```

### Debugging con DAP:

1. Pones breakpoint en línea 2 (`suma = 0`)
2. Ejecutas con `<leader>dc`
3. Avanzas con `<leader>dO` y ves que `numeros = []`
4. Llegas a la línea 5 y ves que `len(numeros) = 0`
5. ¡Descubres que vas a dividir por 0!
6. Agregas validación:

```python
if len(numeros) == 0:
    return 0
```

---

## 🚀 Recomendación Final

### Para tu caso (científico con R/Python/Julia):

#### 🟢 **SÍ habilita DAP si:**

- Trabajas con algoritmos complejos de machine learning
- Analizas grandes datasets y necesitas ver valores intermedios
- Desarrollas paquetes o funciones reutilizables
- Quieres aprender debugging profesional

#### 🔴 **NO lo necesitas si:**

- Solo haces análisis exploratorio con Quarto/Jupyter
- Usas principalmente notebooks interactivos
- Debuggeas con `print()` o `cat()` y te funciona

### Mi sugerencia:

Pruébalo 1 semana. Si no lo usas, desactívalo con:

```lua
-- En lua/plugins/nvim-dap.lua, cambia la línea 9:
enabled = false,  -- Deshabilitar DAP
```

---

## 📚 Recursos Adicionales

- **Documentación oficial:** `:help dap`
- **GitHub:** https://github.com/mfussenegger/nvim-dap
- **Video tutorial:** Busca "nvim-dap tutorial" en YouTube

---

## 🆘 Problemas Comunes

### "DAP no inicia"

- Verifica que tienes un debug adapter instalado para tu lenguaje
- Para Python: Necesitas `debugpy` (viene con nvim-dap-python)

### "No veo las variables"

- Presiona `<leader>dw` para abrir el panel de widgets
- O usa `<leader>dr` para abrir el REPL interactivo

### "Los breakpoints no funcionan"

- Asegúrate de haber iniciado la sesión de debug con `<leader>dc`
- Verifica que el breakpoint esté en una línea ejecutable (no en comentarios)

---

**Última actualización:** 2025-01-03
**Archivo:** `/home/famartinezal/.config/nvim/TUTORIAL_DAP.md`
