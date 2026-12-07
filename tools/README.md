# 🛠️ Carpeta de Herramientas y Utilidades (tools/)

Este directorio contiene los scripts y herramientas de mantenimiento, respaldo, diagnóstico y despliegue para **NEUTRO Switcher Browser**:

---

## 📋 Lista de Herramientas

### 1. `backup_project.bat`
* **Descripción:** Realiza un respaldo integral comprimido en formato `.7z` de todo el proyecto usando 7-Zip (`C:\Program Files\7-Zip\7z.exe`).
* **Comportamiento:** Excluye automáticamente artefactos pesados (`target/`, `.git/`, `.omp/`) y genera un archivo con marca de tiempo única en la carpeta superior del proyecto (ej: `NEUTRO_Switcher_backup_YYYYMMDD_HHMMSS.7z`).
* **Uso:** Doble clic sobre el archivo o ejecución por consola:
  ```cmd
  tools\backup_project.bat
  ```

### 2. `verify_browsers.py`
* **Descripción:** Utilidad de diagnóstico en Python nativo para Windows.
* **Funcionalidad:**
  * Lee la clave de registro del navegador predeterminado actual (`HKCU\...\UserChoice\ProgId`).
  * Inspecciona la presencia y rutas de ejecutables de Google Chrome, Microsoft Edge, Opera, Opera Air/GX, Mozilla Firefox y Brave.
  * Lee y parsea los perfiles de usuario reales desde los archivos de configuración (`Local State` / `profiles.ini`) para comprobar la sincronización del despachador.
* **Uso:**
  ```cmd
  python tools\verify_browsers.py
  ```

### 3. `build_all.bat`
* **Descripción:** Automatiza la compilación unificada de ambas versiones del proyecto:
  * Compila el despachador TUI de alto rendimiento en **Rust** (con `build_release.ps1` e inyección de iconos PE).
  * Ensambla el binario nativo en **FASM x86** (`src\neutro_switcher.asm` a `bin\neutro-switcher.exe`).
  * Muestra el resumen del directorio `bin/`.
* **Uso:**
  ```cmd
  tools\build_all.bat
  ```

### 4. `inject_icon.py` (en la raíz)
* **Descripción:** Inyector de recursos PE mediante la API Win32 (`BeginUpdateResourceW`, `UpdateResourceW`, `EndUpdateResourceW`) para asegurar que el icono `.ico` quede incrustado como `RT_GROUP_ICON` y `RT_ICON` directamente en el ejecutable final para el explorador de Windows y la barra de tareas.
