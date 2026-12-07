# ⚡ NEUTRO Switcher Browser v2.0 (ASM / Nativo)

Despachador y selector de navegadores web ultrarrápido para Windows, reescrito desde cero en **Ensamblador Puro (FASM x86)** y **Rust nativo con TUI Win32** para alcanzar una latencia de inicio prácticamente nula (**< 2 milisegundos**) y un consumo de memoria mínimo (**< 1.5 MB**), reemplazando por completo la versión en PowerShell/WPF.

---

## 🚀 Características Principales

* **Control Completo por Teclado y Mouse:**
  * **Teclado:** Navegación por flechas (`↑`, `↓`, `←`, `→`), `Tab` para alternar columnas, números `1-9` para selección instantánea, `Enter` para lanzar, `C` para copiar la URL, `R` para asociar en Windows y `Esc`/`Q` para salir.
  * **Mouse:** Detección de puntero en tiempo real con efecto *hover* iluminado, clic izquierdo para lanzar cualquier navegador o presionar botones de acción, y soporte para rueda de desplazamiento (*mouse wheel scroll*).
* **Proporciones Numéricas Claras:**
  * El motor de diseño geométrico calcula dinámicamente el ancho exacto de cada columna en cada refresco y cambio de tamaño de ventana:
    $$\text{Ancho Columna} = \frac{\text{Ancho Total} - 2 \cdot \text{Margen} - (N - 1) \cdot \text{Espacio}}{N}$$
    distribuyendo los caracteres sobrantes para mantener simetría matemática perfecta.
* **Cero Parpadeo (Zero-Flicker):**
  * Toda la interfaz se procesa en un búfer en memoria (`screen_buffer`) y se vuelca atómicamente a la consola mediante `WriteConsoleOutputW`.
* **Binario Ultraligero:**
  * Binario ejecutable autónomo (`bin/neutro-switcher.exe` y `bin/neutro-switcher-browser.exe`) sin dependencias de runtimes externos ni frameworks pesados.

---

## ⌨️ Mapa de Controles

| Entrada | Acción |
| :--- | :--- |
| **`←` / `→` o `Tab`** | Alternar entre columnas de navegadores (Chrome, Edge, Opera, Firefox). |
| **`↑` / `↓`** | Navegar entre perfiles dentro de la columna activa. |
| **`1` .. `9`** | **Lanzamiento directo:** Inicia de inmediato el navegador correspondiente a ese número. |
| **`Enter` o `Espacio`** | Abre el navegador y perfil actualmente seleccionados con la URL. |
| **`C` / `c`** | Copia la URL actual al portapapeles de Windows vía Win32 API. |
| **`R` / `r`** | Registra NEUTRO Switcher en el Registro de Windows y abre la configuración de aplicaciones predeterminadas. |
| **`Esc` / `Q` / `q`** | Cierra la aplicación de forma limpia. |
| **Clic Izquierdo (Mouse)** | Lanza el navegador/perfil pulsado o activa el botón del pie de página. |
| **Rueda del Mouse** | Desplaza verticalmente la lista de perfiles si excede la altura visible. |

---

## 🛠️ Compilación y Ejecución

### Ejecución Directa:
```powershell
# Abrir con una URL:
.\bin\neutro-switcher-browser.exe "https://github.com"

# O mediante el launcher:
.\neutro.bat "https://github.com"

# Auto-registro en el sistema como navegador predeterminado:
.\bin\neutro-switcher-browser.exe --register
```

### Re-compilación desde código fuente:
* **Compilación completa (Rust + FASM):** ejecuta `tools\build_all.bat`.
* **Compilación de la versión Rust TUI:** ejecuta `powershell -File .\build_release.ps1`.
* **Compilación de la versión FASM:** ejecuta `build.bat` o:
  ```cmd
  "C:\Program Files (x86)\SASM\FASM\fasm.exe" src\neutro_switcher.asm bin\neutro-switcher.exe
  ```

---

## 📁 Estructura del Proyecto
* `bin/`: Contiene los binarios compilados `neutro-switcher-browser.exe` (Rust TUI) y `neutro-switcher.exe` (FASM), además de `switcher.ini`.
* `src/`: Código fuente en Ensamblador FASM (`neutro_switcher.asm`), C nativo (`neutro_switcher.c`) y Rust (`main.rs`, `browser.rs`, `tui.rs`, `register.rs`, `win32.rs`).
* `tools/`: Directorio de herramientas de mantenimiento, respaldo y diagnóstico. Ver [`tools/README.md`](tools/README.md).
* `legacy_powershell/`: Respaldo histórico del script PowerShell anterior.
* `build.bat` / `build_release.ps1`: Scripts de compilación individuales.
