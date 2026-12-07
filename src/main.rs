// NEUTRO Switcher Browser - Ultra-Fast Native Windows TUI Browser Switcher & URL Dispatcher
// Developed for maximum performance, 0ms startup latency, and full keyboard/mouse control.

mod win32;
mod browser;
mod register;
mod tui;

use std::env;
use std::fs;
use browser::BrowserDetector;
use register::register_as_default_browser;
use tui::{Action, TuiApp};
use win32::copy_to_clipboard;

fn main() {
    let args: Vec<String> = env::args().collect();

    // Check CLI Flags
    if args.len() > 1 {
        let first_arg = &args[1];
        if first_arg.eq_ignore_ascii_case("--register") || first_arg.eq_ignore_ascii_case("/register") {
            if register_as_default_browser() {
                println!("[✓] NEUTRO Switcher Browser registrado exitosamente como manejador de URLs.");
            } else {
                eprintln!("[!] Error al registrar en el Registro de Windows.");
            }
            return;
        }

        if first_arg.eq_ignore_ascii_case("--help") || first_arg.eq_ignore_ascii_case("/?") || first_arg.eq_ignore_ascii_case("-h") {
            println!("NEUTRO Switcher Browser v{}", env!("CARGO_PKG_VERSION"));
            println!("Uso: neutro-switcher-browser.exe [URL | --register | --help]");
            println!("  [URL]        Abre el selector TUI para enrutar el enlace.");
            println!("  --register   Registra la aplicación en el sistema como navegador predeterminado.");
            println!("  --help       Muestra esta ayuda.");
            return;
        }
    }

    // Capture URL argument if passed
    let raw_url = if args.len() > 1 {
        let u = args[1].trim().trim_matches('\"').trim_matches('\'').to_string();
        if !u.is_empty() && !u.starts_with("--") && !u.starts_with('/') {
            Some(u)
        } else {
            None
        }
    } else {
        None
    };

    'main_loop: loop {
        // 1. Scan Installed Browsers and User Profiles
        let detector = BrowserDetector::new();
        if detector.browsers.is_empty() {
            eprintln!("[!] No se detectaron navegadores web compatibles instalados en el sistema.");
            return;
        }

        // 2. Check Optional Fast-Routing Rules (switcher.ini) — solo en el primer arranque
        if let Some(ref u) = raw_url {
            if let Some((b_idx, p_idx)) = check_fast_routing_rules(&detector, u) {
                detector.launch(b_idx, p_idx, Some(u));
                return;
            }
        }

        // 3. Initialize & Run High-Speed Native TUI
        let mut app = match TuiApp::new(&detector, raw_url.clone()) {
            Ok(a) => a,
            Err(e) => {
                eprintln!("[!] Error al inicializar consola TUI: {}", e);
                return;
            }
        };

        loop {
            let action = app.run_event_loop();
            match action {
                Action::Launch(b_idx, p_idx) => {
                    app.restore_console();
                    detector.launch(b_idx, p_idx, raw_url.as_deref());
                    break 'main_loop;
                }
                Action::LaunchSelected => {
                    let col = app.selected_col;
                    let row = app.selected_row;
                    app.restore_console();
                    detector.launch(col, row, raw_url.as_deref());
                    break 'main_loop;
                }
                Action::Refresh => {
                    app.set_status("🔄 Escaneando navegadores instalados...".to_string(), true);
                    // Drop app to release the borrow on detector, then re-scan
                    drop(app);
                    continue 'main_loop;
                }
                Action::CopyUrl => {
                    if let Some(ref u) = raw_url {
                        if copy_to_clipboard(u) {
                            app.set_status("URL copiada exitosamente al portapapeles de Windows.".to_string(), true);
                        } else {
                            app.set_status("Error al acceder al portapapeles.".to_string(), false);
                        }
                    } else {
                        app.set_status("No hay ninguna URL activa para copiar.".to_string(), false);
                    }
                }
                Action::RegisterDefault => {
                    if register_as_default_browser() {
                        app.set_status("Registrado en Windows. Se abrió Configuración para confirmar.".to_string(), true);
                    } else {
                        app.set_status("Error al registrar como navegador predeterminado.".to_string(), false);
                    }
                }
                Action::Quit => {
                    app.restore_console();
                    break 'main_loop;
                }
                Action::None => {}
            }
        }
    }
}

// Optional INI rule checker: allows automatic headless routing if rule matches URL domain
fn check_fast_routing_rules(detector: &BrowserDetector, url: &str) -> Option<(usize, usize)> {
    let current_exe = env::current_exe().ok()?;
    let ini_path = current_exe.parent()?.join("switcher.ini");
    if !ini_path.is_file() {
        return None;
    }

    let content = fs::read_to_string(&ini_path).ok()?;
    let mut in_rules = false;

    for line in content.lines() {
        let trimmed = line.trim();
        if trimmed.starts_with('[') {
            in_rules = trimmed.eq_ignore_ascii_case("[rules]");
            continue;
        }
        if in_rules && !trimmed.starts_with(';') && !trimmed.starts_with('#') {
            if let Some((pattern, target)) = trimmed.split_once('=') {
                let pattern = pattern.trim().to_lowercase();
                let target = target.trim();
                if url.to_lowercase().contains(&pattern) {
                    // Match target browser
                    for (b_idx, b) in detector.browsers.iter().enumerate() {
                        if b.name.to_lowercase().contains(&target.to_lowercase())
                            || b.short_name.to_lowercase().contains(&target.to_lowercase())
                        {
                            return Some((b_idx, 0));
                        }
                    }
                }
            }
        }
    }
    None
}
