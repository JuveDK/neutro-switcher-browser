// High-Performance TUI Engine for NEUTRO Switcher Browser
// Features: Mouse + Keyboard handling, exact mathematical layout, zero-flicker double buffering

use std::cmp::max;
use crate::browser::BrowserDetector;
use crate::win32::*;

// Color Palette Constants
pub const COLOR_BG_DEFAULT: WORD = 0;
pub const COLOR_HEADER_TITLE: WORD = FOREGROUND_GREEN | FOREGROUND_RED | FOREGROUND_INTENSITY; // Bright Yellow/Gold
pub const COLOR_HEADER_BORDER: WORD = FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_INTENSITY; // Bright Cyan
pub const COLOR_URL_LABEL: WORD = FOREGROUND_RED | FOREGROUND_GREEN; // Amber
pub const COLOR_URL_BOX: WORD = FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY | BACKGROUND_BLUE; // Yellow on Blue
pub const COLOR_CARD_SELECTED: WORD = FOREGROUND_GREEN | FOREGROUND_BLUE | FOREGROUND_INTENSITY; // Cyan
pub const COLOR_CARD_NORMAL: WORD = FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED; // Gray
pub const COLOR_DEFAULT_TAG: WORD = FOREGROUND_GREEN | FOREGROUND_INTENSITY; // Bright Green
pub const COLOR_ITEM_NORMAL: WORD = FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED; // White/Gray
pub const COLOR_ITEM_SELECTED: WORD = BACKGROUND_BLUE | BACKGROUND_GREEN | BACKGROUND_INTENSITY | FOREGROUND_RED; // Dark on Bright Cyan
pub const COLOR_ITEM_HOVER: WORD = BACKGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED | FOREGROUND_INTENSITY; // Bright on Dark Blue
pub const COLOR_ITEM_PRIVATE: WORD = FOREGROUND_BLUE | FOREGROUND_RED; // Púrpura tenue (no resaltado)
pub const COLOR_ITEM_PRIVATE_SEL: WORD = BACKGROUND_RED | BACKGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_INTENSITY; // Seleccionado privado
pub const COLOR_ITEM_PRIVATE_HOV: WORD = BACKGROUND_BLUE | BACKGROUND_RED | FOREGROUND_GREEN | FOREGROUND_RED | FOREGROUND_INTENSITY; // Hover privado
pub const COLOR_BTN_NORMAL: WORD = FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_INTENSITY | BACKGROUND_BLUE;
pub const COLOR_BTN_HOVER: WORD = FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY | BACKGROUND_RED | BACKGROUND_GREEN;
pub const COLOR_STATUS_OK: WORD = FOREGROUND_GREEN | FOREGROUND_INTENSITY;
pub const COLOR_STATUS_WARN: WORD = FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY;

#[allow(dead_code)]
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Action {
    None,
    Launch(usize, usize), // (browser_idx, profile_idx)
    LaunchSelected,        // Resolve from current selected_col / selected_row at click time
    CopyUrl,
    RegisterDefault,
    Refresh,               // Re-scan installed browsers
    Quit,
}

#[derive(Clone, Debug)]
pub struct ButtonHitbox {
    pub x_start: i16,
    pub x_end: i16,
    pub y: i16,
    pub action: Action,
    pub label: String,
}

#[derive(Clone, Debug)]
pub struct ProfileHitbox {
    pub browser_idx: usize,
    pub profile_idx: usize,
    pub x_start: i16,
    pub x_end: i16,
    pub y: i16,
}

#[derive(Copy, Clone, Debug)]
pub struct ColumnLayout {
    pub x: i16,
    pub y: i16,
    pub width: i16,
    pub height: i16,
    pub scroll_offset: usize,
}

pub struct TuiApp<'a> {
    pub detector: &'a BrowserDetector,
    pub url: Option<String>,
    pub selected_col: usize,
    pub selected_row: usize,
    pub hovered_col: Option<usize>,
    pub hovered_row: Option<usize>,
    pub hovered_btn: Option<usize>,
    pub column_layouts: Vec<ColumnLayout>,
    pub button_hitboxes: Vec<ButtonHitbox>,
    pub profile_hitboxes: Vec<ProfileHitbox>,
    pub status_msg: Option<(String, bool)>, // (message, is_success)
    h_stdout: HANDLE,
    h_stdin: HANDLE,
    orig_in_mode: DWORD,
    orig_out_mode: DWORD,
    width: i16,
    height: i16,
    screen_buffer: Vec<CHAR_INFO>,
}

impl<'a> TuiApp<'a> {
    pub fn new(detector: &'a BrowserDetector, url: Option<String>) -> Result<Self, String> {
        unsafe {
            let h_stdout = GetStdHandle(STD_OUTPUT_HANDLE);
            let h_stdin = GetStdHandle(STD_INPUT_HANDLE);

            if h_stdout == INVALID_HANDLE_VALUE || h_stdin == INVALID_HANDLE_VALUE {
                return Err("No se pudieron obtener los descriptores estándar de la consola.".to_string());
            }

            let mut orig_in_mode: DWORD = 0;
            let mut orig_out_mode: DWORD = 0;
            GetConsoleMode(h_stdin, &mut orig_in_mode);
            GetConsoleMode(h_stdout, &mut orig_out_mode);

            // Enable Mouse, Window resize events and Extended Flags
            let new_in_mode = (orig_in_mode | ENABLE_MOUSE_INPUT | ENABLE_WINDOW_INPUT | ENABLE_EXTENDED_FLAGS)
                & !ENABLE_QUICK_EDIT_MODE;
            SetConsoleMode(h_stdin, new_in_mode);

            // Hide console cursor
            let cursor_info = CONSOLE_CURSOR_INFO {
                dwSize: 1,
                bVisible: FALSE,
            };
            SetConsoleCursorInfo(h_stdout, &cursor_info);

            // Set Title & Icon
            let title_str = format!("NEUTRO Switcher Browser v{} - Selector de Navegadores", env!("CARGO_PKG_VERSION"));
            let title_wide = to_wide_null(&title_str);
            SetConsoleTitleW(title_wide.as_ptr());
            set_console_icon();

            // Initial column selection: select default browser if found, or 0
            let mut initial_col = 0;
            for (idx, b) in detector.browsers.iter().enumerate() {
                if b.is_default {
                    initial_col = idx;
                    break;
                }
            }

            let num_cols = detector.browsers.len();
            let mut column_layouts = Vec::with_capacity(num_cols);
            for _ in 0..num_cols {
                column_layouts.push(ColumnLayout {
                    x: 0,
                    y: 0,
                    width: 0,
                    height: 0,
                    scroll_offset: 0,
                });
            }

            let mut app = TuiApp {
                detector,
                url,
                selected_col: initial_col,
                selected_row: 0,
                hovered_col: None,
                hovered_row: None,
                hovered_btn: None,
                column_layouts,
                button_hitboxes: Vec::new(),
                profile_hitboxes: Vec::new(),
                status_msg: None,
                h_stdout,
                h_stdin,
                orig_in_mode,
                orig_out_mode,
                width: 100,
                height: 30,
                screen_buffer: Vec::new(),
            };

            app.update_dimensions();
            Ok(app)
        }
    }

    pub fn update_dimensions(&mut self) {
        unsafe {
            let mut csbi: CONSOLE_SCREEN_BUFFER_INFO = std::mem::zeroed();
            if GetConsoleScreenBufferInfo(self.h_stdout, &mut csbi) != 0 {
                let w = (csbi.srWindow.Right - csbi.srWindow.Left + 1).max(70);
                let h = (csbi.srWindow.Bottom - csbi.srWindow.Top + 1).max(18);
                self.width = w;
                self.height = h;
                let buf_size = (w as usize) * (h as usize);
                self.screen_buffer = vec![CHAR_INFO::default(); buf_size];
            }
        }
    }

    // Mathematical Layout Engine: exact column math and remainder distribution
    pub fn calculate_layout(&mut self) {
        self.button_hitboxes.clear();
        self.profile_hitboxes.clear();

        let num_browsers = self.detector.browsers.len();
        if num_browsers == 0 {
            return;
        }

        let margin_x: i16 = 2;
        let gap: i16 = 1;
        let header_height: i16 = 5;
        let footer_height: i16 = 4;

        let total_w = self.width;
        let total_h = self.height;

        let available_w = total_w - (2 * margin_x) - ((num_browsers as i16 - 1) * gap);
        let base_col_w = max(14, available_w / (num_browsers as i16));
        let remainder = max(0, available_w % (num_browsers as i16));

        let card_y = header_height;
        let card_h = max(6, total_h - header_height - footer_height);

        let mut curr_x = margin_x;
        for i in 0..num_browsers {
            let col_w = base_col_w + if (i as i16) < remainder { 1 } else { 0 };
            if i < self.column_layouts.len() {
                self.column_layouts[i].x = curr_x;
                self.column_layouts[i].y = card_y;
                self.column_layouts[i].width = col_w;
                self.column_layouts[i].height = card_h;
            }
            curr_x += col_w + gap;
        }

        // Register profile hitboxes for mouse click / hover
        for (b_idx, b) in self.detector.browsers.iter().enumerate() {
            if b_idx >= self.column_layouts.len() {
                continue;
            }
            let layout = self.column_layouts[b_idx];
            let item_start_y = layout.y + 3; // After card title, separator, status
            let max_visible_items = max(1, (layout.height - 4) as usize);

            for (p_idx, _) in b.profiles.iter().enumerate() {
                if p_idx >= layout.scroll_offset && p_idx < layout.scroll_offset + max_visible_items {
                    let rel_row = (p_idx - layout.scroll_offset) as i16;
                    let item_y = item_start_y + rel_row;
                    self.profile_hitboxes.push(ProfileHitbox {
                        browser_idx: b_idx,
                        profile_idx: p_idx,
                        x_start: layout.x + 1,
                        x_end: layout.x + layout.width - 2,
                        y: item_y,
                    });
                }
            }
        }

        // Footer Action Buttons
        let btn_y = total_h - 3;
        let btn_defs = [
            (" [1] 🚀 Abrir (Enter) ", Action::LaunchSelected),
            (" [2] 📋 Copiar URL (C) ", Action::CopyUrl),
            (" [3] ⚙️ Predeterminado (R) ", Action::RegisterDefault),
            (" [F5] 🔄 Actualizar ", Action::Refresh),
            (" [4] ❌ Salir (ESC) ", Action::Quit),
        ];

        let mut btn_x = margin_x + 1;
        for (label, act) in btn_defs {
            let label_len = label.chars().count() as i16;
            self.button_hitboxes.push(ButtonHitbox {
                x_start: btn_x,
                x_end: btn_x + label_len - 1,
                y: btn_y,
                action: act,
                label: label.to_string(),
            });
            btn_x += label_len + 2;
        }
    }

    // High-Speed Double-Buffered Rendering
    pub fn render(&mut self) {
        // Clear buffer
        for cell in self.screen_buffer.iter_mut() {
            cell.Char.UnicodeChar = ' ' as u16;
            cell.Attributes = COLOR_BG_DEFAULT | FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED;
        }

        let w = self.width;
        let h = self.height;

        // 1. Draw Outer Frame & Header
        self.draw_box(0, 0, w, h, COLOR_HEADER_BORDER);
        let title = format!(" ⚡ NEUTRO SWITCHER BROWSER v{} ⚡ ", env!("CARGO_PKG_VERSION"));
        self.draw_str_centered(0, &title, COLOR_HEADER_TITLE);

        // URL Display
        let url_label = " 🌐 URL: ";
        self.draw_str(2, 1, url_label, COLOR_URL_LABEL);
        let url_str = self.url.as_deref().unwrap_or("Ninguna URL proporcionada (Modo Selector)");
        let max_url_len = (w - 18).max(10) as usize;
        let display_url = if url_str.len() > max_url_len {
            format!("{}...", &url_str[..max_url_len.saturating_sub(3)])
        } else {
            url_str.to_string()
        };
        self.draw_str(11, 1, &format!("[ {} ]", display_url), COLOR_URL_BOX);

        // Subtitle / Shortcuts hint
        let sub_hint = " 🎯 Teclado: [↑↓←→ / Tab] Navegar | [1-9] Seleccionar | [Enter] Lanzar | [Mouse] Clic directo ";
        self.draw_str(2, 2, sub_hint, FOREGROUND_GREEN | FOREGROUND_INTENSITY);

        // Header separator line
        self.draw_h_line(0, 3, w, '─', COLOR_HEADER_BORDER);
        self.set_char(0, 3, '├', COLOR_HEADER_BORDER);
        self.set_char(w - 1, 3, '┤', COLOR_HEADER_BORDER);

        // 2. Draw Browser Cards
        let layouts_copy = self.column_layouts.clone();
        for (b_idx, b) in self.detector.browsers.iter().enumerate() {
            if b_idx >= layouts_copy.len() {
                continue;
            }
            let layout = layouts_copy[b_idx];
            let is_col_selected = b_idx == self.selected_col;
            let is_col_hovered = self.hovered_col == Some(b_idx);

            let card_color = if is_col_selected {
                COLOR_CARD_SELECTED
            } else if is_col_hovered {
                FOREGROUND_GREEN | FOREGROUND_INTENSITY
            } else {
                COLOR_CARD_NORMAL
            };

            // Draw Card Box
            self.draw_box(layout.x, layout.y, layout.width, layout.height, card_color);

            // Card Header: e.g. " [1] Chrome "
            let hotkey_num = b_idx + 1;
            let col_header = format!(" [{}] {} ", hotkey_num, b.short_name);
            let header_color = if is_col_selected {
                BACKGROUND_BLUE | FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY
            } else {
                FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY
            };
            self.draw_str(layout.x + 1, layout.y, &col_header, header_color);

            // Default tag inside header if applicable
            if b.is_default {
                let def_tag = "[✓ DEFAULT]";
                let tag_x = layout.x + layout.width - def_tag.len() as i16 - 2;
                if tag_x > layout.x + col_header.len() as i16 {
                    self.draw_str(tag_x, layout.y, def_tag, COLOR_DEFAULT_TAG);
                }
            }

            // Status row inside card
            let prof_count_str = format!(" Perfiles: {} ", b.profiles.len());
            self.draw_str(layout.x + 1, layout.y + 1, &prof_count_str, FOREGROUND_BLUE | FOREGROUND_GREEN);
            self.draw_h_line(layout.x, layout.y + 2, layout.width, '─', card_color);
            self.set_char(layout.x, layout.y + 2, '├', card_color);
            self.set_char(layout.x + layout.width - 1, layout.y + 2, '┤', card_color);

            // Render profiles in this column
            let max_visible = max(1, (layout.height - 4) as usize);
            let item_start_y = layout.y + 3;

            for (p_idx, prof) in b.profiles.iter().enumerate() {
                if p_idx < layout.scroll_offset || p_idx >= layout.scroll_offset + max_visible {
                    continue;
                }
                let rel_y = item_start_y + (p_idx - layout.scroll_offset) as i16;
                let is_item_selected = is_col_selected && p_idx == self.selected_row;
                let is_item_hovered = self.hovered_col == Some(b_idx) && self.hovered_row == Some(p_idx);

                let item_color = if prof.is_private {
                    if is_item_selected { COLOR_ITEM_PRIVATE_SEL }
                    else if is_item_hovered { COLOR_ITEM_PRIVATE_HOV }
                    else { COLOR_ITEM_PRIVATE }
                } else {
                    if is_item_selected { COLOR_ITEM_SELECTED }
                    else if is_item_hovered { COLOR_ITEM_HOVER }
                    else { COLOR_ITEM_NORMAL }
                };

                let marker = if is_item_selected { "▸ " } else { "  " };
                let inner_width = (layout.width - 4).max(6) as usize;
                let label_text = if prof.full_label.chars().count() > inner_width.saturating_sub(2) {
                    let mut s: String = prof.full_label.chars().take(inner_width.saturating_sub(5)).collect();
                    s.push_str("...");
                    s
                } else {
                    prof.full_label.clone()
                };

                let line_str = format!("{}{:<width$}", marker, label_text, width = inner_width);
                self.draw_str(layout.x + 1, rel_y, &line_str, item_color);
            }

            // Scroll indicator if profiles exceed visible height
            if b.profiles.len() > max_visible {
                let scroll_str = format!("▼ ({}/{})", layout.scroll_offset + max_visible.min(b.profiles.len()), b.profiles.len());
                self.draw_str(layout.x + layout.width - scroll_str.len() as i16 - 2, layout.y + layout.height - 1, &scroll_str, FOREGROUND_GREEN);
            }
        }

        // 3. Footer Action Buttons
        let footer_sep_y = h - 4;
        self.draw_h_line(0, footer_sep_y, w, '─', COLOR_HEADER_BORDER);
        self.set_char(0, footer_sep_y, '├', COLOR_HEADER_BORDER);
        self.set_char(w - 1, footer_sep_y, '┤', COLOR_HEADER_BORDER);

        let btns_copy = self.button_hitboxes.clone();
        for (btn_idx, btn) in btns_copy.iter().enumerate() {
            let is_hovered = self.hovered_btn == Some(btn_idx);
            let btn_color = if is_hovered { COLOR_BTN_HOVER } else { COLOR_BTN_NORMAL };
            self.draw_str(btn.x_start, btn.y, &btn.label, btn_color);
        }

        // 4. Status Message Bar
        let status_y = h - 2;
        if let Some((msg, is_ok)) = &self.status_msg {
            let col = if *is_ok { COLOR_STATUS_OK } else { COLOR_STATUS_WARN };
            self.draw_str(2, status_y, &format!(" 📢 {} ", msg), col);
        } else {
            let tip = " Estado: Listo | Presiona 1-9 para elegir navegador | Enter para abrir | R para asociar protocolo";
            self.draw_str(2, status_y, tip, FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED);
        }

        // 5. Blit screen buffer to Console atomically
        self.flush();
    }

    fn flush(&self) {
        unsafe {
            let mut write_region = SMALL_RECT {
                Left: 0,
                Top: 0,
                Right: self.width - 1,
                Bottom: self.height - 1,
            };
            let buffer_size = COORD {
                X: self.width,
                Y: self.height,
            };
            let buffer_coord = COORD { X: 0, Y: 0 };

            WriteConsoleOutputW(
                self.h_stdout,
                self.screen_buffer.as_ptr(),
                buffer_size,
                buffer_coord,
                &mut write_region,
            );
        }
    }

    // Helper drawing functions
    fn set_char(&mut self, x: i16, y: i16, ch: char, attr: WORD) {
        if x >= 0 && x < self.width && y >= 0 && y < self.height {
            let idx = (y as usize) * (self.width as usize) + (x as usize);
            if idx < self.screen_buffer.len() {
                self.screen_buffer[idx].Char.UnicodeChar = ch as u16;
                self.screen_buffer[idx].Attributes = attr;
            }
        }
    }

    fn draw_str(&mut self, x: i16, y: i16, s: &str, attr: WORD) {
        let mut curr_x = x;
        for ch in s.chars() {
            self.set_char(curr_x, y, ch, attr);
            curr_x += 1;
        }
    }

    fn draw_str_centered(&mut self, y: i16, s: &str, attr: WORD) {
        let len = s.chars().count() as i16;
        let x = max(0, (self.width - len) / 2);
        self.draw_str(x, y, s, attr);
    }

    fn draw_h_line(&mut self, x: i16, y: i16, len: i16, ch: char, attr: WORD) {
        for i in 0..len {
            self.set_char(x + i, y, ch, attr);
        }
    }

    fn draw_v_line(&mut self, x: i16, y: i16, len: i16, ch: char, attr: WORD) {
        for i in 0..len {
            self.set_char(x, y + i, ch, attr);
        }
    }

    fn draw_box(&mut self, x: i16, y: i16, w: i16, h: i16, attr: WORD) {
        if w < 2 || h < 2 {
            return;
        }
        self.set_char(x, y, '┌', attr);
        self.set_char(x + w - 1, y, '┐', attr);
        self.set_char(x, y + h - 1, '└', attr);
        self.set_char(x + w - 1, y + h - 1, '┘', attr);

        self.draw_h_line(x + 1, y, w - 2, '─', attr);
        self.draw_h_line(x + 1, y + h - 1, w - 2, '─', attr);
        self.draw_v_line(x, y + 1, h - 2, '│', attr);
        self.draw_v_line(x + w - 1, y + 1, h - 2, '│', attr);
    }

    // Main Interactive Event Loop: Keyboard & Mouse
    pub fn run_event_loop(&mut self) -> Action {
        let mut input_records = [unsafe { std::mem::zeroed::<INPUT_RECORD>() }; 32];
        let mut events_read: DWORD = 0;

        self.calculate_layout();
        self.render();

        loop {
            unsafe {
                if ReadConsoleInputW(self.h_stdin, input_records.as_mut_ptr(), 32, &mut events_read) == 0 {
                    continue;
                }
            }

            let mut needs_render = false;

            for i in 0..(events_read as usize) {
                let rec = &input_records[i];
                match rec.EventType {
                    WINDOW_BUFFER_SIZE_EVENT => {
                        self.update_dimensions();
                        self.calculate_layout();
                        needs_render = true;
                    }
                    KEY_EVENT => {
                        let k = unsafe { rec.Event.KeyEvent };
                        if k.bKeyDown != 0 {
                            if let Some(action) = self.handle_key(k) {
                                return action;
                            }
                            needs_render = true;
                        }
                    }
                    MOUSE_EVENT => {
                        let m = unsafe { rec.Event.MouseEvent };
                        if let Some(action) = self.handle_mouse(m, &mut needs_render) {
                            return action;
                        }
                    }
                    _ => {}
                }
            }

            if needs_render {
                self.calculate_layout();
                self.render();
            }
        }
    }

    fn handle_key(&mut self, k: KEY_EVENT_RECORD) -> Option<Action> {
        let vk = k.wVirtualKeyCode;
        let ch = unsafe { k.uChar.UnicodeChar };

        // Direct numeric shortcuts (1 to 9)
        if ch >= '1' as u16 && ch <= '9' as u16 {
            let col_idx = (ch - '1' as u16) as usize;
            if col_idx < self.detector.browsers.len() {
                self.selected_col = col_idx;
                self.selected_row = 0;
                // Instant launch on hotkey or select
                return Some(Action::Launch(self.selected_col, self.selected_row));
            }
        }

        match vk {
            VK_ESCAPE => return Some(Action::Quit),
            VK_F5 => return Some(Action::Refresh),
            VK_RETURN | VK_SPACE => {
                return Some(Action::Launch(self.selected_col, self.selected_row));
            }
            VK_LEFT => {
                if self.selected_col > 0 {
                    self.selected_col -= 1;
                    self.adjust_row_selection();
                }
            }
            VK_RIGHT | VK_TAB => {
                if self.selected_col + 1 < self.detector.browsers.len() {
                    self.selected_col += 1;
                } else if vk == VK_TAB {
                    self.selected_col = 0;
                }
                self.adjust_row_selection();
            }
            VK_UP => {
                if self.selected_row > 0 {
                    self.selected_row -= 1;
                    self.ensure_visible_selection();
                }
            }
            VK_DOWN => {
                let max_profiles = self.detector.browsers.get(self.selected_col).map_or(0, |b| b.profiles.len());
                if self.selected_row + 1 < max_profiles {
                    self.selected_row += 1;
                    self.ensure_visible_selection();
                }
            }
            _ => {
                // Character hotkeys
                match ch as u8 as char {
                    'c' | 'C' => return Some(Action::CopyUrl),
                    'r' | 'R' => return Some(Action::RegisterDefault),
                    'q' | 'Q' => return Some(Action::Quit),
                    _ => {}
                }
            }
        }
        None
    }

    fn handle_mouse(&mut self, m: MOUSE_EVENT_RECORD, needs_render: &mut bool) -> Option<Action> {
        let mx = m.dwMousePosition.X;
        let my = m.dwMousePosition.Y;

        // 1. Mouse Move / Hover
        if m.dwEventFlags == MOUSE_MOVED {
            let mut new_hover_btn = None;
            for (idx, btn) in self.button_hitboxes.iter().enumerate() {
                if my == btn.y && mx >= btn.x_start && mx <= btn.x_end {
                    new_hover_btn = Some(idx);
                    break;
                }
            }

            let mut new_hover_col = None;
            let mut new_hover_row = None;
            for (idx, layout) in self.column_layouts.iter().enumerate() {
                if mx >= layout.x && mx < layout.x + layout.width && my >= layout.y && my < layout.y + layout.height {
                    new_hover_col = Some(idx);
                    break;
                }
            }

            for p_hit in &self.profile_hitboxes {
                if my == p_hit.y && mx >= p_hit.x_start && mx <= p_hit.x_end {
                    new_hover_col = Some(p_hit.browser_idx);
                    new_hover_row = Some(p_hit.profile_idx);
                    break;
                }
            }

            if self.hovered_btn != new_hover_btn || self.hovered_col != new_hover_col || self.hovered_row != new_hover_row {
                self.hovered_btn = new_hover_btn;
                self.hovered_col = new_hover_col;
                self.hovered_row = new_hover_row;
                *needs_render = true;
            }
        }

        // 2. Mouse Click
        if m.dwButtonState & FROM_LEFT_1ST_BUTTON_PRESSED != 0 && m.dwEventFlags == 0 {
            // Check button hitboxes
            for btn in &self.button_hitboxes {
                if my == btn.y && mx >= btn.x_start && mx <= btn.x_end {
                    let resolved = match btn.action {
                        Action::LaunchSelected => Action::Launch(self.selected_col, self.selected_row),
                        other => other,
                    };
                    return Some(resolved);
                }
            }

            // Check profile click
            for p_hit in &self.profile_hitboxes {
                if my == p_hit.y && mx >= p_hit.x_start && mx <= p_hit.x_end {
                    self.selected_col = p_hit.browser_idx;
                    self.selected_row = p_hit.profile_idx;
                    return Some(Action::Launch(self.selected_col, self.selected_row));
                }
            }

            // Check card header click to select column
            for (idx, layout) in self.column_layouts.iter().enumerate() {
                if mx >= layout.x && mx < layout.x + layout.width && my >= layout.y && my < layout.y + 3 {
                    self.selected_col = idx;
                    self.selected_row = 0;
                    *needs_render = true;
                    break;
                }
            }
        }

        // 3. Mouse Wheel Scroll
        if m.dwEventFlags == MOUSE_WHEELED {
            let high_word = ((m.dwButtonState >> 16) & 0xFFFF) as i16;
            let scroll_up = high_word > 0;
            if let Some(col_idx) = self.hovered_col.or(Some(self.selected_col)) {
                if col_idx < self.column_layouts.len() {
                    let layout = &mut self.column_layouts[col_idx];
                    let max_profiles = self.detector.browsers.get(col_idx).map_or(0, |b| b.profiles.len());
                    let max_visible = max(1, (layout.height - 4) as usize);

                    if scroll_up {
                        if layout.scroll_offset > 0 {
                            layout.scroll_offset -= 1;
                            *needs_render = true;
                        }
                    } else {
                        if layout.scroll_offset + max_visible < max_profiles {
                            layout.scroll_offset += 1;
                            *needs_render = true;
                        }
                    }
                }
            }
        }

        None
    }

    fn adjust_row_selection(&mut self) {
        let max_profiles = self.detector.browsers.get(self.selected_col).map_or(0, |b| b.profiles.len());
        if self.selected_row >= max_profiles {
            self.selected_row = max_profiles.saturating_sub(1);
        }
        self.ensure_visible_selection();
    }

    fn ensure_visible_selection(&mut self) {
        if self.selected_col < self.column_layouts.len() {
            let layout = &mut self.column_layouts[self.selected_col];
            let max_visible = max(1, (layout.height - 4) as usize);
            if self.selected_row < layout.scroll_offset {
                layout.scroll_offset = self.selected_row;
            } else if self.selected_row >= layout.scroll_offset + max_visible {
                layout.scroll_offset = self.selected_row - max_visible + 1;
            }
        }
    }

    pub fn set_status(&mut self, msg: String, is_ok: bool) {
        self.status_msg = Some((msg, is_ok));
        self.calculate_layout();
        self.render();
    }

    pub fn restore_console(&self) {
        unsafe {
            SetConsoleMode(self.h_stdin, self.orig_in_mode);
            SetConsoleMode(self.h_stdout, self.orig_out_mode);
            let cursor_info = CONSOLE_CURSOR_INFO {
                dwSize: 25,
                bVisible: TRUE,
            };
            SetConsoleCursorInfo(self.h_stdout, &cursor_info);
        }
    }
}

impl<'a> Drop for TuiApp<'a> {
    fn drop(&mut self) {
        self.restore_console();
    }
}
