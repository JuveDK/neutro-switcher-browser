// Windows Default Browser Self-Registration Module
use std::env;
use std::ptr;
use crate::win32::*;

/// Registra NEUTRO Switcher Browser en el registro de Windows como navegador instalado
/// y abre Configuración → Aplicaciones predeterminadas directo a la entrada de NEUTRO.
///
/// En Windows 11, la selección final siempre la hace el usuario con un clic;
/// esto hace todo lo demás automáticamente para que ese clic sea lo único necesario.
pub fn register_as_default_browser() -> bool {
    let current_exe = match env::current_exe() {
        Ok(path) => path.to_string_lossy().to_string(),
        Err(_) => return false,
    };

    let prog_id = "NEUTROSwitcherBrowserURL";
    let app_key = "NEUTROSwitcherBrowser";
    let app_display = "NEUTRO Switcher Browser";
    let cmd_str = format!("\"{}\" \"%1\"", current_exe);
    let icon_str = format!("\"{}\",0", current_exe);

    // ─── 1. ProgID con icono ─────────────────────────────────────────────────
    let prog_id_path = format!("Software\\Classes\\{}", prog_id);
    let hkey_prog = create_or_open_key(HKEY_CURRENT_USER, &prog_id_path);
    if !hkey_prog.is_null() {
        set_string_value(hkey_prog, "", &format!("{} URL Handler", app_display));
        set_string_value(hkey_prog, "URL Protocol", "");
        set_string_value(hkey_prog, "FriendlyTypeName", &format!("{} URL", app_display));
        unsafe { RegCloseKey(hkey_prog); }
    }

    // Icono del ProgID (lo ve Windows en Configuración)
    let icon_sub = format!("Software\\Classes\\{}\\DefaultIcon", prog_id);
    let hkey_icon = create_or_open_key(HKEY_CURRENT_USER, &icon_sub);
    if !hkey_icon.is_null() {
        set_string_value(hkey_icon, "", &icon_str);
        unsafe { RegCloseKey(hkey_icon); }
    }

    // ─── 2. shell\open\command ────────────────────────────────────────────────
    let cmd_sub = format!("Software\\Classes\\{}\\shell\\open\\command", prog_id);
    let hkey_cmd = create_or_open_key(HKEY_CURRENT_USER, &cmd_sub);
    if !hkey_cmd.is_null() {
        set_string_value(hkey_cmd, "", &cmd_str);
        unsafe { RegCloseKey(hkey_cmd); }
    }

    // ─── 3. Capabilities ─────────────────────────────────────────────────────
    let cap_path = format!("Software\\{}\\Capabilities", app_key);
    let hkey_cap = create_or_open_key(HKEY_CURRENT_USER, &cap_path);
    if !hkey_cap.is_null() {
        set_string_value(hkey_cap, "ApplicationName", app_display);
        set_string_value(hkey_cap, "ApplicationDescription",
            "Selector ultrarrápido de navegadores web para Windows");
        set_string_value(hkey_cap, "ApplicationIcon", &icon_str);
        unsafe { RegCloseKey(hkey_cap); }
    }

    // ─── 4. URLAssociations ───────────────────────────────────────────────────
    let url_assoc = format!("Software\\{}\\Capabilities\\URLAssociations", app_key);
    let hkey_url = create_or_open_key(HKEY_CURRENT_USER, &url_assoc);
    if !hkey_url.is_null() {
        set_string_value(hkey_url, "http",  prog_id);
        set_string_value(hkey_url, "https", prog_id);
        set_string_value(hkey_url, "ftp",   prog_id);
        unsafe { RegCloseKey(hkey_url); }
    }

    // ─── 5. FileAssociations ──────────────────────────────────────────────────
    let file_assoc = format!("Software\\{}\\Capabilities\\FileAssociations", app_key);
    let hkey_file = create_or_open_key(HKEY_CURRENT_USER, &file_assoc);
    if !hkey_file.is_null() {
        set_string_value(hkey_file, ".html", prog_id);
        set_string_value(hkey_file, ".htm",  prog_id);
        set_string_value(hkey_file, ".xhtml", prog_id);
        unsafe { RegCloseKey(hkey_file); }
    }

    // ─── 6. RegisteredApplications ───────────────────────────────────────────
    let reg_apps = "Software\\RegisteredApplications";
    let hkey_apps = create_or_open_key(HKEY_CURRENT_USER, reg_apps);
    if !hkey_apps.is_null() {
        let cap_val = format!("Software\\{}\\Capabilities", app_key);
        set_string_value(hkey_apps, app_display, &cap_val);
        unsafe { RegCloseKey(hkey_apps); }
    }

    // ─── 7. App registration para Configuración ───────────────────────────────
    // Registra la app en HKCU\Software\Classes\Applications\<exe> para que
    // aparezca en el diálogo "Elegir otra aplicación"
    let exe_name = std::path::Path::new(&current_exe)
        .file_name()
        .map(|n| n.to_string_lossy().to_string())
        .unwrap_or_else(|| "neutro-switcher-browser.exe".to_string());

    let app_class = format!("Software\\Classes\\Applications\\{}", exe_name);
    let hkey_appclass = create_or_open_key(HKEY_CURRENT_USER, &app_class);
    if !hkey_appclass.is_null() {
        set_string_value(hkey_appclass, "FriendlyAppName", app_display);
        unsafe { RegCloseKey(hkey_appclass); }
    }

    let app_open_cmd = format!("Software\\Classes\\Applications\\{}\\shell\\open\\command", exe_name);
    let hkey_opencmd = create_or_open_key(HKEY_CURRENT_USER, &app_open_cmd);
    if !hkey_opencmd.is_null() {
        set_string_value(hkey_opencmd, "", &cmd_str);
        unsafe { RegCloseKey(hkey_opencmd); }
    }

    let app_icon_key = format!("Software\\Classes\\Applications\\{}\\DefaultIcon", exe_name);
    let hkey_appicon = create_or_open_key(HKEY_CURRENT_USER, &app_icon_key);
    if !hkey_appicon.is_null() {
        set_string_value(hkey_appicon, "", &icon_str);
        unsafe { RegCloseKey(hkey_appicon); }
    }

    // ─── 8. Abrir Configuración → Apps predeterminadas → NEUTRO ──────────────
    // Windows 11: ms-settings:defaultapps abre directamente la pantalla correcta.
    // El uri ms-settings:defaultapps?registeredAppUser= solo funciona para apps empaquetadas.
    // La forma más directa para apps Win32 es abrir la pantalla de configuración
    // que lista los navegadores registrados.
    let open_verb = to_wide_null("open");
    let settings_uri = to_wide_null("ms-settings:defaultapps");
    unsafe {
        ShellExecuteW(
            ptr::null_mut(),
            open_verb.as_ptr(),
            settings_uri.as_ptr(),
            ptr::null(),
            ptr::null(),
            1, // SW_SHOWNORMAL
        );
    }

    true
}

fn create_or_open_key(root: HKEY, subkey: &str) -> HKEY {
    let wide_key = to_wide_null(subkey);
    let mut hkey_result: HKEY = ptr::null_mut();
    let mut disposition: DWORD = 0;
    unsafe {
        let status = RegCreateKeyExW(
            root,
            wide_key.as_ptr(),
            0,
            ptr::null_mut(),
            0,
            KEY_ALL_ACCESS,
            ptr::null_mut(),
            &mut hkey_result,
            &mut disposition,
        );
        if status == 0 {
            hkey_result
        } else {
            ptr::null_mut()
        }
    }
}

fn set_string_value(hkey: HKEY, val_name: &str, val_str: &str) {
    let wide_name = to_wide_null(val_name);
    let wide_data = to_wide_null(val_str);
    let bytes_len = (wide_data.len() * 2) as DWORD;
    unsafe {
        RegSetValueExW(
            hkey,
            if val_name.is_empty() { ptr::null() } else { wide_name.as_ptr() },
            0,
            REG_SZ,
            wide_data.as_ptr() as *const u8,
            bytes_len,
        );
    }
}
