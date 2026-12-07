// Browser and Profile Detection Engine for Windows
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::ptr;
use crate::win32::*;

#[derive(Clone, Debug)]
pub struct ProfileInfo {
    pub directory: Option<String>,
    pub name: String,
    pub full_label: String,
    pub is_private: bool,  // true = sesión privada/incógnito
}

#[derive(Clone, Debug)]
pub struct BrowserInfo {
    pub name: String,
    pub short_name: String,
    pub exe_path: PathBuf,
    pub is_default: bool,
    pub profiles: Vec<ProfileInfo>,
}

#[allow(dead_code)]
pub struct BrowserDetector {
    pub browsers: Vec<BrowserInfo>,
    pub default_prog_id: Option<String>,
}

impl BrowserDetector {
    pub fn new() -> Self {
        let default_prog_id = Self::get_default_prog_id();
        let mut browsers = Vec::new();

        // 1. Google Chrome
        if let Some(exe) = Self::find_chrome_exe() {
            let local_app_data = env::var("LOCALAPPDATA").unwrap_or_default();
            let user_data = Path::new(&local_app_data).join("Google\\Chrome\\User Data");
            let mut profiles = Self::get_chromium_profiles(&user_data);
            profiles.push(ProfileInfo { directory: None, name: "Incógnito".to_string(), full_label: "🕶 Incógnito".to_string(), is_private: true });
            let is_default = default_prog_id.as_deref().map_or(false, |id| {
                id.eq_ignore_ascii_case("ChromeHTML") || id.eq_ignore_ascii_case("ChromeHTM")
            });
            browsers.push(BrowserInfo {
                name: "Google Chrome".to_string(),
                short_name: "Chrome".to_string(),
                exe_path: exe,
                is_default,
                profiles,
            });
        }

        // 2. Microsoft Edge
        if let Some(exe) = Self::find_edge_exe() {
            let local_app_data = env::var("LOCALAPPDATA").unwrap_or_default();
            let user_data = Path::new(&local_app_data).join("Microsoft\\Edge\\User Data");
            let mut profiles = Self::get_chromium_profiles(&user_data);
            profiles.push(ProfileInfo { directory: None, name: "InPrivate".to_string(), full_label: "🕶 InPrivate".to_string(), is_private: true });
            let is_default = default_prog_id.as_deref().map_or(false, |id| {
                id.eq_ignore_ascii_case("MSEdgeHTM") || id.eq_ignore_ascii_case("MSEdgeHTML")
            });
            browsers.push(BrowserInfo {
                name: "Microsoft Edge".to_string(),
                short_name: "Edge".to_string(),
                exe_path: exe,
                is_default,
                profiles,
            });
        }

        // 3. Opera Stable
        if let Some(exe) = Self::find_opera_exe() {
            let user_data = Self::find_existing_dir(&[
                Path::new(&env::var("APPDATA").unwrap_or_default()).join("Opera Software\\Opera Stable"),
                Path::new(&env::var("APPDATA").unwrap_or_default()).join("Opera Software\\Opera"),
                Path::new(&env::var("LOCALAPPDATA").unwrap_or_default()).join("Opera Software\\Opera Stable"),
            ]).unwrap_or_else(|| Path::new(&env::var("APPDATA").unwrap_or_default()).join("Opera Software\\Opera Stable"));

            let mut profiles = Self::get_chromium_profiles(&user_data);
            profiles.push(ProfileInfo { directory: None, name: "Privado".to_string(), full_label: "🕶 Privado".to_string(), is_private: true });
            let is_default = default_prog_id.as_deref().map_or(false, |id| {
                id.eq_ignore_ascii_case("OperaStable") || id.eq_ignore_ascii_case("OperaHTML")
            });
            browsers.push(BrowserInfo {
                name: "Opera".to_string(),
                short_name: "Opera".to_string(),
                exe_path: exe,
                is_default,
                profiles,
            });
        }

        // 4. Opera Air / GX
        if let Some(exe) = Self::find_opera_air_exe() {
            let user_data = Self::find_existing_dir(&[
                Path::new(&env::var("APPDATA").unwrap_or_default()).join("Opera Software\\Opera Air Stable"),
                Path::new(&env::var("APPDATA").unwrap_or_default()).join("Opera Software\\Opera Air"),
                Path::new(&env::var("APPDATA").unwrap_or_default()).join("Opera Software\\Opera GX Stable"),
                Path::new(&env::var("LOCALAPPDATA").unwrap_or_default()).join("Opera Software\\Opera Air Stable"),
            ]).unwrap_or_else(|| Path::new(&env::var("APPDATA").unwrap_or_default()).join("Opera Software\\Opera Air Stable"));

            let mut profiles = Self::get_chromium_profiles(&user_data);
            profiles.push(ProfileInfo { directory: None, name: "Privado".to_string(), full_label: "🕶 Privado".to_string(), is_private: true });
            let is_default = default_prog_id.as_deref().map_or(false, |id| {
                id.to_lowercase().contains("operaair") || id.to_lowercase().contains("opera air")
            });
            browsers.push(BrowserInfo {
                name: "Opera Air".to_string(),
                short_name: "Opera Air".to_string(),
                exe_path: exe,
                is_default,
                profiles,
            });
        }

        // 5. Mozilla Firefox
        if let Some(exe) = Self::find_firefox_exe() {
            let app_data = env::var("APPDATA").unwrap_or_default();
            let profiles_ini = Path::new(&app_data).join("Mozilla\\Firefox\\profiles.ini");
            let mut profiles = Self::get_firefox_profiles(&profiles_ini);
            profiles.push(ProfileInfo { directory: None, name: "Privado".to_string(), full_label: "🕶 Ventana Privada".to_string(), is_private: true });
            let is_default = default_prog_id.as_deref().map_or(false, |id| {
                let lower = id.to_lowercase();
                lower.starts_with("firefoxurl") || lower.starts_with("firefoxhtml")
            });
            browsers.push(BrowserInfo {
                name: "Mozilla Firefox".to_string(),
                short_name: "Firefox".to_string(),
                exe_path: exe,
                is_default,
                profiles,
            });
        }

        // 6. Brave Browser
        if let Some(exe) = Self::find_brave_exe() {
            let local_app_data = env::var("LOCALAPPDATA").unwrap_or_default();
            let user_data = Path::new(&local_app_data).join("BraveSoftware\\Brave-Browser\\User Data");
            let mut profiles = Self::get_chromium_profiles(&user_data);
            profiles.push(ProfileInfo { directory: None, name: "Incógnito".to_string(), full_label: "🕶 Incógnito".to_string(), is_private: true });
            let is_default = default_prog_id.as_deref().map_or(false, |id| {
                let lower = id.to_lowercase();
                lower.starts_with("bravehtml") || lower.starts_with("braveurl")
            });
            browsers.push(BrowserInfo {
                name: "Brave Browser".to_string(),
                short_name: "Brave".to_string(),
                exe_path: exe,
                is_default,
                profiles,
            });
        }

        BrowserDetector {
            browsers,
            default_prog_id,
        }
    }

    fn get_default_prog_id() -> Option<String> {
        let subkey = to_wide_null("Software\\Microsoft\\Windows\\Shell\\Associations\\UrlAssociations\\https\\UserChoice");
        let val_name = to_wide_null("ProgId");
        let mut hkey: HKEY = ptr::null_mut();

        unsafe {
            if RegOpenKeyExW(HKEY_CURRENT_USER, subkey.as_ptr(), 0, KEY_READ, &mut hkey) == 0 {
                let mut buffer = [0u16; 256];
                let mut cb_data = (buffer.len() * 2) as DWORD;
                let mut dw_type: DWORD = 0;
                let status = RegQueryValueExW(
                    hkey,
                    val_name.as_ptr(),
                    ptr::null_mut(),
                    &mut dw_type,
                    buffer.as_mut_ptr() as *mut u8,
                    &mut cb_data,
                );
                RegCloseKey(hkey);
                if status == 0 {
                    let len = (cb_data / 2) as usize;
                    let slice = &buffer[..len.saturating_sub(1)];
                    return Some(String::from_utf16_lossy(slice).trim().to_string());
                }
            }
        }
        None
    }

    fn find_existing_dir(candidates: &[PathBuf]) -> Option<PathBuf> {
        for p in candidates {
            if p.is_dir() {
                return Some(p.clone());
            }
        }
        None
    }

    fn find_from_registry(reg_keys: &[&str]) -> Option<PathBuf> {
        for key in reg_keys {
            let subkey_str = format!("Software\\Clients\\StartMenuInternet\\{}\\shell\\open\\command", key);
            let subkey = to_wide_null(&subkey_str);
            let mut hkey: HKEY = ptr::null_mut();

            for root in [HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE] {
                unsafe {
                    if RegOpenKeyExW(root, subkey.as_ptr(), 0, KEY_READ, &mut hkey) == 0 {
                        let mut buffer = [0u16; 512];
                        let mut cb_data = (buffer.len() * 2) as DWORD;
                        let mut dw_type: DWORD = 0;
                        let status = RegQueryValueExW(
                            hkey,
                            ptr::null(), // default value
                            ptr::null_mut(),
                            &mut dw_type,
                            buffer.as_mut_ptr() as *mut u8,
                            &mut cb_data,
                        );
                        RegCloseKey(hkey);
                        if status == 0 && cb_data > 0 {
                            let len = (cb_data / 2) as usize;
                            let slice = &buffer[..len.saturating_sub(1)];
                            let raw = String::from_utf16_lossy(slice);
                            let cleaned = raw.trim().trim_matches('\"');
                            let p = PathBuf::from(cleaned);
                            if p.is_file() {
                                return Some(p);
                            }
                        }
                    }
                }
            }
        }
        None
    }

    fn find_chrome_exe() -> Option<PathBuf> {
        if let Some(p) = Self::find_from_registry(&["Google Chrome", "ChromeHTML"]) {
            return Some(p);
        }
        let candidates = [
            format!("{}\\Google\\Chrome\\Application\\chrome.exe", env::var("ProgramFiles").unwrap_or_default()),
            format!("{}\\Google\\Chrome\\Application\\chrome.exe", env::var("ProgramW6432").unwrap_or_default()),
            format!("{}\\Google\\Chrome\\Application\\chrome.exe", env::var("LOCALAPPDATA").unwrap_or_default()),
            format!("{}\\Google\\Chrome\\Application\\chrome.exe", env::var("ProgramFiles(x86)").unwrap_or_default()),
        ];
        for path in &candidates {
            let p = PathBuf::from(path);
            if p.is_file() {
                return Some(p);
            }
        }
        None
    }

    fn find_edge_exe() -> Option<PathBuf> {
        if let Some(p) = Self::find_from_registry(&["Microsoft Edge", "MSEdgeHTM"]) {
            return Some(p);
        }
        let candidates = [
            format!("{}\\Microsoft\\Edge\\Application\\msedge.exe", env::var("ProgramFiles(x86)").unwrap_or_default()),
            format!("{}\\Microsoft\\Edge\\Application\\msedge.exe", env::var("ProgramFiles").unwrap_or_default()),
            format!("{}\\Microsoft\\Edge\\Application\\msedge.exe", env::var("ProgramW6432").unwrap_or_default()),
            format!("{}\\Microsoft\\Edge\\Application\\msedge.exe", env::var("LOCALAPPDATA").unwrap_or_default()),
        ];
        for path in &candidates {
            let p = PathBuf::from(path);
            if p.is_file() {
                return Some(p);
            }
        }
        None
    }

    fn find_opera_exe() -> Option<PathBuf> {
        if let Some(p) = Self::find_from_registry(&["OperaStable", "Opera Stable", "Opera"]) {
            return Some(p);
        }
        let candidates = [
            "D:\\Opera\\opera.exe".to_string(),
            "D:\\OPERA\\opera.exe".to_string(),
            format!("{}\\Programs\\Opera\\launcher.exe", env::var("LOCALAPPDATA").unwrap_or_default()),
            format!("{}\\Programs\\Opera\\opera.exe", env::var("LOCALAPPDATA").unwrap_or_default()),
            format!("{}\\Opera\\launcher.exe", env::var("ProgramFiles").unwrap_or_default()),
            format!("{}\\Opera\\opera.exe", env::var("ProgramFiles").unwrap_or_default()),
        ];
        for path in &candidates {
            let p = PathBuf::from(path);
            if p.is_file() {
                return Some(p);
            }
        }
        None
    }

    fn find_opera_air_exe() -> Option<PathBuf> {
        if let Some(p) = Self::find_from_registry(&["Opera AirStable", "Opera Air", "OperaAirStable", "Opera GX", "OperaGXStable"]) {
            return Some(p);
        }
        let candidates = [
            format!("{}\\Opera Air\\opera.exe", env::var("ProgramFiles").unwrap_or_default()),
            format!("{}\\Opera Air\\opera.exe", env::var("ProgramW6432").unwrap_or_default()),
            format!("{}\\Opera Air\\launcher.exe", env::var("ProgramFiles").unwrap_or_default()),
            "C:\\Program Files\\Opera Air\\opera.exe".to_string(),
            "D:\\Opera Air\\opera.exe".to_string(),
            format!("{}\\Programs\\Opera Air\\opera.exe", env::var("LOCALAPPDATA").unwrap_or_default()),
            format!("{}\\Programs\\Opera Air\\launcher.exe", env::var("LOCALAPPDATA").unwrap_or_default()),
            format!("{}\\Opera Air\\opera.exe", env::var("ProgramFiles(x86)").unwrap_or_default()),
            format!("{}\\Opera Air\\launcher.exe", env::var("ProgramFiles(x86)").unwrap_or_default()),
        ];
        for path in &candidates {
            let p = PathBuf::from(path);
            if p.is_file() {
                return Some(p);
            }
        }
        None
    }

    fn find_firefox_exe() -> Option<PathBuf> {
        if let Some(p) = Self::find_from_registry(&["FIREFOX.EXE", "Mozilla Firefox", "Firefox"]) {
            return Some(p);
        }
        let candidates = [
            format!("{}\\Mozilla Firefox\\firefox.exe", env::var("ProgramFiles").unwrap_or_default()),
            format!("{}\\Mozilla Firefox\\firefox.exe", env::var("ProgramW6432").unwrap_or_default()),
            format!("{}\\Mozilla Firefox\\firefox.exe", env::var("ProgramFiles(x86)").unwrap_or_default()),
            format!("{}\\Mozilla Firefox\\firefox.exe", env::var("LOCALAPPDATA").unwrap_or_default()),
        ];
        for path in &candidates {
            let p = PathBuf::from(path);
            if p.is_file() {
                return Some(p);
            }
        }
        None
    }

    fn find_brave_exe() -> Option<PathBuf> {
        if let Some(p) = Self::find_from_registry(&["Brave", "BraveSoftware", "BraveHTML"]) {
            return Some(p);
        }
        let candidates = [
            format!("{}\\BraveSoftware\\Brave-Browser\\Application\\brave.exe", env::var("LOCALAPPDATA").unwrap_or_default()),
            format!("{}\\BraveSoftware\\Brave-Browser\\Application\\brave.exe", env::var("ProgramFiles").unwrap_or_default()),
            format!("{}\\BraveSoftware\\Brave-Browser\\Application\\brave.exe", env::var("ProgramW6432").unwrap_or_default()),
        ];
        for path in &candidates {
            let p = PathBuf::from(path);
            if p.is_file() {
                return Some(p);
            }
        }
        None
    }

    // Fast zero-dependency JSON extractor for Chromium Local State profiles
    // Uses brace-depth tracking to correctly parse nested JSON objects.
    fn get_chromium_profiles(user_data_path: &Path) -> Vec<ProfileInfo> {
        let mut results = Vec::new();
        let local_state_path = user_data_path.join("Local State");

        let content = match fs::read_to_string(&local_state_path) {
            Ok(c) => c,
            Err(_) => {
                return vec![ProfileInfo {
                    directory: None,
                    name: "Perfil Principal".to_string(),
                    full_label: "Perfil Principal".to_string(),
                    is_private: false,
                }];
            }
        };

        // Locate the "info_cache" section
        let ic_pos = match content.find("\"info_cache\"") {
            Some(p) => p,
            None => {
                return vec![ProfileInfo {
                    directory: None,
                    name: "Perfil Principal".to_string(),
                    full_label: "Perfil Principal".to_string(),
                    is_private: false,
                }];
            }
        };

        let bytes = content.as_bytes();
        let len = bytes.len();

        // Skip past "info_cache": to the opening '{'
        let mut i = ic_pos + 12; // len("\"info_cache\"") == 12
        while i < len && bytes[i] != b'{' { i += 1; }
        if i >= len { return Self::fallback_profile(); }
        i += 1; // consume opening '{'

        // depth == 1  → we are inside info_cache, a key here is a profile directory name
        // depth == 2  → we are inside a profile object, look for "name" key
        // depth > 2   → ignore completely
        let mut depth: usize = 1;
        let mut current_dir: Option<String> = None;
        let mut current_name: Option<String> = None;

        while i < len && depth > 0 {
            match bytes[i] {
                b'"' => {
                    // Read the full quoted string, respecting backslash escapes
                    i += 1; // skip opening quote
                    let str_start = i;
                    while i < len {
                        if bytes[i] == b'\\' {
                            i += 2; // skip escaped char
                        } else if bytes[i] == b'"' {
                            break;
                        } else {
                            i += 1;
                        }
                    }
                    let str_bytes = &bytes[str_start..i];
                    let s = String::from_utf8_lossy(str_bytes).into_owned();
                    i += 1; // skip closing quote

                    if depth == 1 {
                        // This is a profile directory key ("Default", "Profile 1", etc.)
                        if s == "Default" || s.starts_with("Profile ") || s.starts_with("Guest") {
                            // Save as current directory; flush previous if complete
                            if let (Some(dir), name_opt) = (current_dir.take(), current_name.take()) {
                                let name = name_opt.unwrap_or_else(|| dir.clone());
                                let full_label = if name == dir { name.clone() } else { format!("{} ({})", name, dir) };
                                results.push(ProfileInfo { directory: Some(dir), name, full_label, is_private: false });
                            }
                            current_dir = Some(s);
                            current_name = None;
                        }
                    } else if depth == 2 && s == "name" {
                        // Next non-whitespace should be ':', then a quoted string value
                        while i < len && bytes[i] != b':' && bytes[i] != b'"' { i += 1; }
                        if i < len && bytes[i] == b':' { i += 1; }
                        while i < len && bytes[i] != b'"' { i += 1; }
                        if i >= len { break; }
                        i += 1; // skip opening quote of value
                        let val_start = i;
                        while i < len {
                            if bytes[i] == b'\\' { i += 2; }
                            else if bytes[i] == b'"' { break; }
                            else { i += 1; }
                        }
                        let val = String::from_utf8_lossy(&bytes[val_start..i]).into_owned();
                        i += 1; // skip closing quote
                        if !val.trim().is_empty() && current_name.is_none() {
                            current_name = Some(val);
                        }
                    }
                }
                b'{' => {
                    depth += 1;
                    i += 1;
                }
                b'}' => {
                    depth -= 1;
                    if depth == 1 {
                        // Closed a profile object — save it
                        if let Some(dir) = current_dir.take() {
                            let name = current_name.take().unwrap_or_else(|| dir.clone());
                            let full_label = if name == dir { name.clone() } else { format!("{} ({})", name, dir) };
                            results.push(ProfileInfo { directory: Some(dir), name, full_label, is_private: false });
                        }
                    }
                    i += 1;
                }
                _ => {
                    i += 1;
                }
            }
        }

        if results.is_empty() {
            Self::fallback_profile()
        } else {
            results.sort_by(|a, b| a.full_label.to_lowercase().cmp(&b.full_label.to_lowercase()));
            results
        }
    }

    fn fallback_profile() -> Vec<ProfileInfo> {
        vec![ProfileInfo {
            directory: None,
            name: "Perfil Principal".to_string(),
            full_label: "Perfil Principal".to_string(),
            is_private: false,
        }]
    }

    #[allow(dead_code)]
    fn extract_json_field(json_obj: &str, field: &str) -> Option<String> {
        let pattern = format!("\"{}\"", field);
        if let Some(p) = json_obj.find(&pattern) {
            let after = &json_obj[p + pattern.len()..];
            if let Some(colon) = after.find(':') {
                let val_part = after[colon + 1..].trim_start();
                if val_part.starts_with('\"') {
                    let text = &val_part[1..];
                    if let Some(end_q) = text.find('\"') {
                        let val = &text[..end_q];
                        if !val.trim().is_empty() {
                            return Some(val.to_string());
                        }
                    }
                }
            }
        }
        None
    }

    // Fast INI parser for Firefox profiles.ini
    fn get_firefox_profiles(ini_path: &Path) -> Vec<ProfileInfo> {
        let mut results = Vec::new();
        if let Ok(content) = fs::read_to_string(ini_path) {
            let mut current_name = String::new();
            let mut current_path = String::new();
            let mut in_profile = false;

            for line in content.lines() {
                let trimmed = line.trim();
                if trimmed.starts_with('[') && trimmed.ends_with(']') {
                    if in_profile && !current_name.is_empty() {
                        results.push(ProfileInfo {
                            directory: Some(current_path.clone()),
                            name: current_name.clone(),
                            full_label: current_name.clone(),
                            is_private: false,
                        });
                    }
                    in_profile = trimmed.starts_with("[Profile") || trimmed.starts_with("[Install");
                    current_name.clear();
                    current_path.clear();
                } else if in_profile {
                    if let Some(name) = trimmed.strip_prefix("Name=") {
                        current_name = name.trim().to_string();
                    } else if let Some(path) = trimmed.strip_prefix("Path=") {
                        current_path = path.trim().to_string();
                    }
                }
            }

            if in_profile && !current_name.is_empty() {
                results.push(ProfileInfo {
                    directory: Some(current_path),
                    name: current_name.clone(),
                    full_label: current_name,
                    is_private: false,
                });
            }
        }

        if results.is_empty() {
            results.push(ProfileInfo {
                directory: None,
                name: "Perfil por defecto".to_string(),
                full_label: "Perfil por defecto".to_string(),
                is_private: false,
            });
        } else {
            results.sort_by(|a, b| a.full_label.to_lowercase().cmp(&b.full_label.to_lowercase()));
        }
        results
    }

    pub fn launch(&self, browser_idx: usize, profile_idx: usize, url: Option<&str>) -> bool {
        if browser_idx >= self.browsers.len() {
            return false;
        }
        let b = &self.browsers[browser_idx];
        let p = b.profiles.get(profile_idx);

        let exe_str = b.exe_path.to_string_lossy().to_string();
        let mut cmd_args = format!("\"{}\"", exe_str);

        // Check if private session
        let is_private = p.map_or(false, |prof| prof.is_private);

        if is_private {
            // Private/incognito flag depends on browser
            match b.short_name.as_str() {
                "Chrome" | "Brave"  => cmd_args.push_str(" --incognito"),
                "Edge"              => cmd_args.push_str(" --inprivate"),
                "Opera" | "Opera Air" => cmd_args.push_str(" --private"),
                "Firefox"           => cmd_args.push_str(" -private-window"),
                _                   => cmd_args.push_str(" --incognito"),
            }
        } else {
            // Profile flags for normal profiles
            if let Some(prof) = p {
                if let Some(dir) = &prof.directory {
                    if b.short_name == "Firefox" {
                        cmd_args.push_str(&format!(" -P \"{}\"", prof.name));
                    } else {
                        cmd_args.push_str(&format!(" --profile-directory=\"{}\"", dir));
                    }
                }
            }
        }

        // URL flag
        if let Some(u) = url {
            if !u.trim().is_empty() {
                cmd_args.push_str(&format!(" \"{}\"", u.trim()));
            }
        }

        // Direct Win32 CreateProcessW
        let mut cmd_wide = to_wide_null(&cmd_args);
        let mut si: STARTUPINFOW = unsafe { std::mem::zeroed() };
        si.cb = std::mem::size_of::<STARTUPINFOW>() as DWORD;
        let mut pi: PROCESS_INFORMATION = unsafe { std::mem::zeroed() };

        let success = unsafe {
            CreateProcessW(
                ptr::null(),
                cmd_wide.as_mut_ptr(),
                ptr::null_mut(),
                ptr::null_mut(),
                FALSE,
                0,
                ptr::null_mut(),
                ptr::null(),
                &mut si,
                &mut pi,
            )
        };

        if success != 0 {
            unsafe {
                CloseHandle(pi.hProcess);
                CloseHandle(pi.hThread);
            }
            true
        } else {
            false
        }
    }
}
