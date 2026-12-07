# 📐 ARQUITECTURA, LÓGICA Y ESPECIFICACIÓN TÉCNICA
## NEUTRO Switcher Browser v2.0 (Dual-Engine: ASM x86 & Rust Win32 TUI)

---

## 1. 🎯 Propósito y Visión del Sistema

**NEUTRO Switcher Browser** es un despachador y selector universal de navegadores web para el entorno Windows. Su función principal es interceptar la invocación de protocolos web (`http://`, `https://`, `ftp://`) y formatos de documento (`.html`, `.htm`, `.xhtml`), permitiendo al usuario elegir de forma instantánea el navegador y perfil deseado mediante una interfaz de consola interactiva (TUI) de latencia ultra baja, o bien enrutar de forma automática según reglas preconfiguradas.

### Comparativa Arquitectónica de Versiones

| Dimensión | Versión Legacy (PowerShell / WPF) | Versión v2.0 (FASM Puro x86) | Versión v2.0 (Rust Win32 TUI Nativa) |
|---|---|---|---|
| **Tecnología base** | PowerShell 5.1 + .NET CLR + WPF | Ensamblador Puro (FASM x86 PE32) | Rust 2021 + Win32 API FFI directa |
| **Tiempo de arranque** | ~2.500 ms – 4.000 ms (carga de CLR) | **< 2 ms** (instantáneo al clic) | **< 4 ms** (arranque nativo) |
| **Consumo de memoria** | ~85 MB – 120 MB RAM | **< 1.5 MB RAM** | **< 3 MB RAM** |
| **Tamaño del binario** | Dependiente de runtimes (.NET / PS) | **~52 KB** (`bin/neutro-switcher.exe`) | **~550 KB** (`bin/neutro-switcher-browser.exe`) |
| **Dependencias externas**| Requiere .NET Framework y PowerShell | Cero dependencias externas | Cero dependencias externas |
| **Manejo de entrada** | Solo mouse / controles WPF estándar | Teclado completo (1-9, flechas) + Ratón | Teclado completo (1-9, flechas) + Ratón |
| **Manejo de perfiles** | Estático básico | Extracción JSON de `Local State` | Parser tolerante y dinámico multi-perfil |

---

## 2. ⚙️ Ciclo de Vida y Flujo Lógico de Ejecución

```text
[ Windows / Usuario abre un enlace o ejecuta el programa ]
                          │
                          ▼
            [ 1. Parseo de Argumentos CLI ]
            ├─ ¿Argumento = "--register"? ──► Registra ProgID y Capabilities en HKCU y abre configuración.
            ├─ ¿Argumento = "--help"?     ──► Muestra uso por consola (o MessageBox en ASM) y finaliza.
            ├─ ¿Argumento = "URL"?        ──► Sanitiza y almacena URL destino para el despacho.
            └─ ¿Sin argumentos?           ──► Modo selector puro con URL vacía.
                          │
                          ▼
        [ 2. Detección Dinámica del Sistema (BrowserDetector) ]
        ├─ Escanea rutas de instalación en Registro y ProgramFiles/LocalAppData:
        │  Chrome, Edge, Opera, Opera Air/GX, Firefox y Brave.
        ├─ Lee `Local State` (Chromium) extrayendo perfiles reales de usuario y sesiones de incógnito.
        ├─ Lee `profiles.ini` (Firefox) extrayendo perfiles registrados y modo privado.
        └─ Consulta ProgID predeterminado en Shell\Associations\UrlAssociations\https\UserChoice.
                          │
                          ▼
        [ 3. Comprobación de Reglas de Enrutamiento (switcher.ini) ]
        └─ Si la URL coincide con un dominio registrado en [rules], despacha y sale sin mostrar UI.
                          │
                          ▼
        [ 4. Inicialización del Subsistema Win32 de Consola ]
        ├─ Obtiene CONIN$ y CONOUT$ mediante GetStdHandle.
        ├─ Activa ENABLE_MOUSE_INPUT, ENABLE_WINDOW_INPUT y desactiva ENABLE_QUICK_EDIT_MODE.
        ├─ Oculta el cursor de consola y establece el título e icono embebido (WM_SETICON).
        └─ Asigna búfer de doble búfer CHAR_INFO en memoria (`screen_buffer`).
                          │
                          ▼
        [ 5. Cálculo Geométrico Simétrico (CalcLayout) ]
        └─ Distribución matemática exacta de columnas y botones según ancho/alto de pantalla.
                          │
                          ▼
        [ 6. Renderizado Atómico Zero-Flicker ]
        └─ Dibuja en memoria y vuelca la pantalla con una única llamada WriteConsoleOutputW.
                          │
                          ▼
             [ 7. Bucle de Eventos (Event Loop) ]
             ├─ Teclas '1'..'9'  ──► Lanza navegador correspondiente de forma instantánea.
             ├─ Tecla 'Enter'    ──► Lanza el navegador y perfil actualmente seleccionados.
             ├─ Flechas / Tab    ──► Navegación bidireccional entre columnas y filas de perfiles.
             ├─ Tecla 'C'        ──► Copia URL al portapapeles de Windows (OpenClipboard API).
             ├─ Tecla 'R'        ──► Autoregistro en Windows y apertura de ms-settings:defaultapps.
             ├─ Tecla 'F5'       ──► Re-escaneo dinámico en caliente de navegadores.
             ├─ Tecla 'Esc'/'Q'  ──► Salida limpia restaurando atributos y modos de consola.
             ├─ Hover Mouse      ──► Iluminación reactiva en tiempo real sobre tarjetas y botones.
             ├─ Clic Izquierdo   ──► Selección o lanzamiento directo del elemento pulsado.
             └─ Rueda de Mouse   ──► Scroll vertical sobre listas de perfiles extensas.
                          │
                          ▼
       [ 8. Despacho del Proceso (CreateProcessW) ]
       ├─ Construye la línea de comandos con flags de perfil (--profile-directory / -P / --incognito).
       ├─ Restaura la consola original (cursor y modos de entrada/salida).
       └─ Ejecuta el navegador vía CreateProcessW y finaliza con código 0.
```

---

## 3. 🗄️ Arquitectura de Registro en Windows (Default Browser Handler)

Para que Windows reconozca formalmente a NEUTRO Switcher Browser como aplicación candidata a navegador web predeterminado, se crean y gestionan las siguientes claves en el Registro de Windows bajo `HKEY_CURRENT_USER` (sin necesidad de elevación de privilegios UAC):

### A. Definición del ProgID de Protocolo
* **Clave:** `HKCU\Software\Classes\NEUTROSwitcherBrowserURL`
  * `(Default)` = `"NEUTRO Switcher Browser URL Handler"`
  * `URL Protocol` = `""`
  * `FriendlyTypeName` = `"NEUTRO Switcher Browser URL"`
* **Icono:** `HKCU\Software\Classes\NEUTROSwitcherBrowserURL\DefaultIcon`
  * `(Default)` = `"<Ruta>\neutro-switcher-browser.exe,0"`
* **Comando:** `HKCU\Software\Classes\NEUTROSwitcherBrowserURL\shell\open\command`
  * `(Default)` = `'"<Ruta>\neutro-switcher-browser.exe" "%1"'`

### B. Registro de Capacidades (Capabilities)
* **Clave:** `HKCU\Software\NEUTROSwitcherBrowser\Capabilities`
  * `ApplicationName` = `"NEUTRO Switcher Browser"`
  * `ApplicationDescription` = `"Selector ultrarrápido de navegadores web para Windows"`
  * `ApplicationIcon` = `"<Ruta>\neutro-switcher-browser.exe,0"`
* **Asociaciones de URL (`URLAssociations`):**
  * `http`  = `"NEUTROSwitcherBrowserURL"`
  * `https` = `"NEUTROSwitcherBrowserURL"`
  * `ftp`   = `"NEUTROSwitcherBrowserURL"`
* **Asociaciones de Archivos (`FileAssociations`):**
  * `.html`  = `"NEUTROSwitcherBrowserURL"`
  * `.htm`   = `"NEUTROSwitcherBrowserURL"`
  * `.xhtml` = `"NEUTROSwitcherBrowserURL"`

### C. Registro en Aplicaciones del Sistema (RegisteredApplications)
* **Clave:** `HKCU\Software\RegisteredApplications`
  * `"NEUTRO Switcher Browser"` = `"Software\NEUTROSwitcherBrowser\Capabilities"`

### D. Registro de Aplicación Win32
* **Clave:** `HKCU\Software\Classes\Applications\neutro-switcher-browser.exe`
  * `FriendlyAppName` = `"NEUTRO Switcher Browser"`
  * `DefaultIcon` = `"<Ruta>\neutro-switcher-browser.exe,0"`
  * `shell\open\command` = `'"<Ruta>\neutro-switcher-browser.exe" "%1"'`

---

## 4. 📐 Especificación Matemática del Motor de Distribución TUI

Para garantizar simetría visual independientemente de las dimensiones de la ventana de consola, se emplea una formulación de distribución con residuo:

$$\text{Ancho\_Disponible} = \text{Ancho\_Total} - 2 \cdot \text{Margen} - (N - 1) \cdot \text{Separador}$$

$$\text{Ancho\_Base} = \left\lfloor \frac{\text{Ancho\_Disponible}}{N} \right\rfloor, \quad \text{Residuo} = \text{Ancho\_Disponible} \pmod N$$

Cada columna $i$ (con $0 \le i < N$) recibe un ancho ajustado:
$$\text{Ancho}_i = \text{Ancho\_Base} + \begin{cases} 1 & \text{si } i < \text{Residuo} \\ 0 & \text{si } i \ge \text{Residuo} \end{cases}$$

$$\text{Posición\_X}_i = \text{Margen} + \sum_{k=0}^{i-1} (\text{Ancho}_k + \text{Separador})$$

Esto previene distorsiones o solapamientos cuando el ancho de consola no es múltiplo exacto del número de navegadores detectados.

---

## 5. 🛠️ Suite de Mantenimiento y Herramientas (`tools/`)

El proyecto cuenta con un entorno de utilidades especializadas ubicadas en `tools/`:

1. **`tools/backup_project.bat`**:
   * Generador de respaldos seguros con 7-Zip (`C:\Program Files\7-Zip\7z.exe`).
   * Excluye automáticamente directorios de compilación pesados (`target/`, `.git/`, `.omp/`).
   * Asigna sello de tiempo formal (`YYYYMMDD_HHMMSS`) en la raíz externa.
2. **`tools/verify_browsers.py`**:
   * Herramienta diagnóstica que analiza las entradas de registro de Windows (`HKCU\...\UserChoice`), valida rutas físicas de instaladores y realiza ingeniería inversa sobre los perfiles reales de Chrome, Edge, Opera y Firefox.
3. **`tools/build_all.bat`**:
   * Pipeline de compilación unificada: ensambla el binario nativo FASM x86 e invoca `build_release.ps1` para generar y empaquetar el binario de Rust.
4. **`inject_icon.py`**:
   * Script de inyección binaria PE Win32 para incrustar grupos de iconos multirresolución (`RT_GROUP_ICON` / `RT_ICON`) en ejecutables de 32 y 64 bits.

---

## 6. 📝 Registro de Reparaciones Técnicas Realizadas (Changelog)

### [v2.0.1] - Auditoría y Reparación Integral
* **Corrección en selección de lanzamiento (`src/main.rs`)**:
  * **Problema:** La acción `Action::LaunchSelected` despachaba con valores fijos `(0, 0)` independientemente de la selección de columna o perfil activa en la TUI.
  * **Solución:** Se vinculó el despacho a `(app.selected_col, app.selected_row)`.
* **Detección robusta de navegadores predeterminados (`src/browser.rs`)**:
  * **Problema:** En Windows 10/11, Firefox y Brave generan identificadores de ProgId con hashes dinámicos (ej: `FirefoxURL-308046B0AF4A39CB`), provocando que la comparación estricta devolviera siempre falso.
  * **Solución:** Se implementó coincidencia insensible a mayúsculas con validación por prefijo (`starts_with`).
* **Desacoplamiento de rutas de compilación (`build_release.ps1` y `neutro.bat`)**:
  * **Problema:** `build_release.ps1` asumía una ruta estática `target\release\...`, fallando en entornos donde `CARGO_TARGET_DIR` apunta a cachés dedicadas fuera de la raíz. Asimismo, invocaba un intérprete de python con ruta absoluta inexistente.
  * **Solución:** Se implementó resolución dinámica de la ruta del ejecutable y autodetección del binario Python en el `PATH` con fallback seguro al compilador de recursos integrado de Rust (`embed-resource`).
* **Documentación y Centralización de Herramientas**:
  * Se organizó el directorio `tools/` con documentación dedicada (`tools/README.md`) y referencias cruzadas en el `README.md` principal.
