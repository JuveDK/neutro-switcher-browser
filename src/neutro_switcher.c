/*
 * NEUTRO Switcher Browser v2.0
 * Ultra-fast Native Win32 TUI Browser Switcher & URL Dispatcher
 * Features: Full Mouse & Keyboard Control, Exact Proportions Layout, Zero-Flicker Double Buffering
 * Author: JDK / NEUTRO Architecture
 */

#define UNICODE
#define _UNICODE
#define WIN32_LEAN_AND_MEAN

#include <windows.h>
#include <shellapi.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

#define MAX_BROWSERS 8
#define MAX_PROFILES 32
#define MAX_PATH_LEN 512
#define MAX_NAME_LEN 128
#define MAX_BUFFER_CELLS (160 * 60)

// Color Attributes
#define COLOR_BG_DEFAULT 0
#define COLOR_HEADER_TITLE (FOREGROUND_GREEN | FOREGROUND_RED | FOREGROUND_INTENSITY)
#define COLOR_HEADER_BORDER (FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_INTENSITY)
#define COLOR_URL_LABEL (FOREGROUND_RED | FOREGROUND_GREEN)
#define COLOR_URL_BOX (FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY | BACKGROUND_BLUE)
#define COLOR_CARD_SELECTED (FOREGROUND_GREEN | FOREGROUND_BLUE | FOREGROUND_INTENSITY)
#define COLOR_CARD_NORMAL (FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED)
#define COLOR_DEFAULT_TAG (FOREGROUND_GREEN | FOREGROUND_INTENSITY)
#define COLOR_ITEM_NORMAL (FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED)
#define COLOR_ITEM_SELECTED (BACKGROUND_BLUE | BACKGROUND_GREEN | BACKGROUND_INTENSITY | FOREGROUND_RED)
#define COLOR_ITEM_HOVER (BACKGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED | FOREGROUND_INTENSITY)
#define COLOR_BTN_NORMAL (FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_INTENSITY | BACKGROUND_BLUE)
#define COLOR_BTN_HOVER (FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY | BACKGROUND_RED | BACKGROUND_GREEN)
#define COLOR_STATUS_OK (FOREGROUND_GREEN | FOREGROUND_INTENSITY)
#define COLOR_STATUS_WARN (FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY)

typedef struct {
    wchar_t name[MAX_NAME_LEN];
    wchar_t directory[MAX_NAME_LEN];
    wchar_t full_label[MAX_NAME_LEN * 2];
} ProfileInfo;

typedef struct {
    wchar_t name[MAX_NAME_LEN];
    wchar_t short_name[MAX_NAME_LEN];
    wchar_t exe_path[MAX_PATH_LEN];
    int is_default;
    int profile_count;
    ProfileInfo profiles[MAX_PROFILES];
} BrowserInfo;

typedef struct {
    short x;
    short y;
    short width;
    short height;
    int scroll_offset;
} ColumnLayout;

typedef enum {
    ACT_NONE = 0,
    ACT_LAUNCH,
    ACT_COPY_URL,
    ACT_REGISTER,
    ACT_QUIT
} ActionType;

typedef struct {
    short x_start;
    short x_end;
    short y;
    ActionType action;
    wchar_t label[64];
} ButtonHitbox;

typedef struct {
    int browser_idx;
    int profile_idx;
    short x_start;
    short x_end;
    short y;
} ProfileHitbox;

// Global Application State
static BrowserInfo g_browsers[MAX_BROWSERS];
static int g_browser_count = 0;
static wchar_t g_target_url[2048] = {0};
static int g_has_url = 0;

static HANDLE g_h_stdout = NULL;
static HANDLE g_h_stdin = NULL;
static DWORD g_orig_in_mode = 0;
static DWORD g_orig_out_mode = 0;

static short g_win_w = 100;
static short g_win_h = 30;
static CHAR_INFO g_screen_buffer[MAX_BUFFER_CELLS];

static int g_selected_col = 0;
static int g_selected_row = 0;
static int g_hovered_col = -1;
static int g_hovered_row = -1;
static int g_hovered_btn = -1;

static ColumnLayout g_columns[MAX_BROWSERS];
static ButtonHitbox g_buttons[8];
static int g_button_count = 0;
static ProfileHitbox g_prof_hitboxes[MAX_BROWSERS * MAX_PROFILES];
static int g_prof_hitbox_count = 0;

static wchar_t g_status_msg[256] = {0};
static int g_status_is_ok = 1;

// Function Prototypes
void InitConsole(void);
void RestoreConsole(void);
void DetectBrowsers(void);
void ParseChromiumProfiles(const wchar_t *user_data_path, BrowserInfo *b);
void ParseFirefoxProfiles(const wchar_t *app_data, BrowserInfo *b);
int FileExistsW(const wchar_t *path);
int RegisterDefaultBrowser(void);
int LaunchBrowser(int b_idx, int p_idx, const wchar_t *url);
void CopyUrlToClipboard(const wchar_t *url);

void UpdateDimensions(void);
void CalculateLayout(void);
void Render(void);
void SetCell(short x, short y, wchar_t ch, WORD attr);
void DrawStr(short x, short y, const wchar_t *str, WORD attr);
void DrawStrCentered(short y, const wchar_t *str, WORD attr);
void DrawHLine(short x, short y, short len, wchar_t ch, WORD attr);
void DrawVLine(short x, short y, short len, wchar_t ch, WORD attr);
void DrawBox(short x, short y, short w, short h, WORD attr);

ActionType RunEventLoop(void);

// ==========================================
// MAIN ENTRY POINT
// ==========================================
int wmain(int argc, wchar_t *argv[]) {
    // 1. Process Command Line Arguments
    if (argc > 1) {
        if (_wcsicmp(argv[1], L"--register") == 0 || _wcsicmp(argv[1], L"/register") == 0) {
            if (RegisterDefaultBrowser()) {
                wprintf(L"[✓] NEUTRO Switcher Browser registrado exitosamente como manejador de URLs.\n");
            } else {
                wprintf(L"[!] Error al registrar en el Registro de Windows.\n");
            }
            return 0;
        }
        if (_wcsicmp(argv[1], L"--help") == 0 || _wcsicmp(argv[1], L"/?") == 0 || _wcsicmp(argv[1], L"-h") == 0) {
            wprintf(L"NEUTRO Switcher Browser v2.0 (Win32 Native TUI / ASM-Level Optimization)\n");
            wprintf(L"Uso: neutro-switcher.exe [URL | --register | --help]\n");
            wprintf(L"  [URL]        Despacha o abre el selector TUI para enrutar el enlace.\n");
            wprintf(L"  --register   Registra la aplicacion en Windows como navegador predeterminado.\n");
            wprintf(L"  --help       Muestra este mensaje de ayuda.\n");
            return 0;
        }

        // Check if argument is URL or file
        if (argv[1][0] != L'-' && argv[1][0] != L'/') {
            wcsncpy(g_target_url, argv[1], 2047);
            g_has_url = 1;
        }
    }

    // 2. Detect Browsers and Profiles
    DetectBrowsers();
    if (g_browser_count == 0) {
        MessageBoxW(NULL, L"No se detectaron navegadores web compatibles instalados.", L"NEUTRO Switcher", MB_OK | MB_ICONWARNING);
        return 1;
    }

    // 3. Initialize Console TUI
    InitConsole();
    UpdateDimensions();

    // 4. Main Event Loop
    int running = 1;
    while (running) {
        ActionType act = RunEventLoop();
        switch (act) {
            case ACT_LAUNCH:
                RestoreConsole();
                LaunchBrowser(g_selected_col, g_selected_row, g_has_url ? g_target_url : NULL);
                running = 0;
                break;
            case ACT_COPY_URL:
                if (g_has_url) {
                    CopyUrlToClipboard(g_target_url);
                    wcsncpy(g_status_msg, L"URL copiada exitosamente al portapapeles.", 255);
                    g_status_is_ok = 1;
                } else {
                    wcsncpy(g_status_msg, L"No hay ninguna URL activa para copiar.", 255);
                    g_status_is_ok = 0;
                }
                CalculateLayout();
                Render();
                break;
            case ACT_REGISTER:
                if (RegisterDefaultBrowser()) {
                    wcsncpy(g_status_msg, L"Registrado en Windows. Se abrio Configuracion para confirmar.", 255);
                    g_status_is_ok = 1;
                } else {
                    wcsncpy(g_status_msg, L"Error al registrar en Windows.", 255);
                    g_status_is_ok = 0;
                }
                CalculateLayout();
                Render();
                break;
            case ACT_QUIT:
                RestoreConsole();
                running = 0;
                break;
            default:
                break;
        }
    }

    RestoreConsole();
    return 0;
}

// ==========================================
// CONSOLE INITIALIZATION & RESTORATION
// ==========================================
void InitConsole(void) {
    g_h_stdout = GetStdHandle(STD_OUTPUT_HANDLE);
    g_h_stdin = GetStdHandle(STD_INPUT_HANDLE);

    GetConsoleMode(g_h_stdin, &g_orig_in_mode);
    GetConsoleMode(g_h_stdout, &g_orig_out_mode);

    // Enable Mouse, Window resize events and Extended Flags
    DWORD in_mode = (g_orig_in_mode | ENABLE_MOUSE_INPUT | ENABLE_WINDOW_INPUT | ENABLE_EXTENDED_FLAGS) & ~ENABLE_QUICK_EDIT_MODE;
    SetConsoleMode(g_h_stdin, in_mode);

    // Hide console cursor
    CONSOLE_CURSOR_INFO c_info = {1, FALSE};
    SetConsoleCursorInfo(g_h_stdout, &c_info);

    SetConsoleTitleW(L"NEUTRO Switcher Browser - Selector TUI Nativo");
}

void RestoreConsole(void) {
    if (g_h_stdin && g_orig_in_mode) {
        SetConsoleMode(g_h_stdin, g_orig_in_mode);
    }
    if (g_h_stdout && g_orig_out_mode) {
        SetConsoleMode(g_h_stdout, g_orig_out_mode);
        CONSOLE_CURSOR_INFO c_info = {25, TRUE};
        SetConsoleCursorInfo(g_h_stdout, &c_info);
    }
}

void UpdateDimensions(void) {
    CONSOLE_SCREEN_BUFFER_INFO csbi;
    if (GetConsoleScreenBufferInfo(g_h_stdout, &csbi)) {
        short w = csbi.srWindow.Right - csbi.srWindow.Left + 1;
        short h = csbi.srWindow.Bottom - csbi.srWindow.Top + 1;
        if (w < 70) w = 70;
        if (h < 18) h = 18;
        if (w > 160) w = 160;
        if (h > 60) h = 60;
        g_win_w = w;
        g_win_h = h;
    }
}

// ==========================================
// EXACT MATHEMATICAL PROPORTIONS LAYOUT
// ==========================================
void CalculateLayout(void) {
    g_button_count = 0;
    g_prof_hitbox_count = 0;

    if (g_browser_count == 0) return;

    short margin_x = 2;
    short gap = 1;
    short header_h = 5;
    short footer_h = 4;

    short total_w = g_win_w;
    short total_h = g_win_h;

    short available_w = total_w - (2 * margin_x) - ((short)(g_browser_count - 1) * gap);
    short base_col_w = available_w / (short)g_browser_count;
    if (base_col_w < 14) base_col_w = 14;
    short remainder = available_w % (short)g_browser_count;
    if (remainder < 0) remainder = 0;

    short card_y = header_h;
    short card_h = total_h - header_h - footer_h;
    if (card_h < 6) card_h = 6;

    short curr_x = margin_x;
    for (int i = 0; i < g_browser_count; i++) {
        short col_w = base_col_w + (i < remainder ? 1 : 0);
        g_columns[i].x = curr_x;
        g_columns[i].y = card_y;
        g_columns[i].width = col_w;
        g_columns[i].height = card_h;
        curr_x += col_w + gap;
    }

    // Register Profile hitboxes for mouse click / hover
    for (int b_idx = 0; b_idx < g_browser_count; b_idx++) {
        ColumnLayout *col = &g_columns[b_idx];
        BrowserInfo *b = &g_browsers[b_idx];
        short item_start_y = col->y + 3;
        int max_visible = col->height - 4;
        if (max_visible < 1) max_visible = 1;

        for (int p_idx = 0; p_idx < b->profile_count; p_idx++) {
            if (p_idx >= col->scroll_offset && p_idx < col->scroll_offset + max_visible) {
                short rel_y = item_start_y + (short)(p_idx - col->scroll_offset);
                if (g_prof_hitbox_count < MAX_BROWSERS * MAX_PROFILES) {
                    ProfileHitbox *ph = &g_prof_hitboxes[g_prof_hitbox_count++];
                    ph->browser_idx = b_idx;
                    ph->profile_idx = p_idx;
                    ph->x_start = col->x + 1;
                    ph->x_end = col->x + col->width - 2;
                    ph->y = rel_y;
                }
            }
        }
    }

    // Footer Action Buttons
    short btn_y = total_h - 3;
    const wchar_t *btn_labels[] = {
        L" [1] 🚀 Abrir Seleccionado (Enter) ",
        L" [2] 📋 Copiar URL (C) ",
        L" [3] ⚙️ Predeterminado (R) ",
        L" [4] ❌ Salir (ESC) "
    };
    ActionType btn_acts[] = { ACT_LAUNCH, ACT_COPY_URL, ACT_REGISTER, ACT_QUIT };

    short btn_x = margin_x + 1;
    for (int i = 0; i < 4; i++) {
        short label_len = (short)wcslen(btn_labels[i]);
        if (g_button_count < 8) {
            ButtonHitbox *btn = &g_buttons[g_button_count++];
            btn->x_start = btn_x;
            btn->x_end = btn_x + label_len - 1;
            btn->y = btn_y;
            btn->action = btn_acts[i];
            wcsncpy(btn->label, btn_labels[i], 63);
            btn_x += label_len + 2;
        }
    }
}

// ==========================================
// ZERO-FLICKER DOUBLE-BUFFERED RENDERING
// ==========================================
void SetCell(short x, short y, wchar_t ch, WORD attr) {
    if (x >= 0 && x < g_win_w && y >= 0 && y < g_win_h) {
        int idx = y * g_win_w + x;
        if (idx < MAX_BUFFER_CELLS) {
            g_screen_buffer[idx].Char.UnicodeChar = ch;
            g_screen_buffer[idx].Attributes = attr;
        }
    }
}

void DrawStr(short x, short y, const wchar_t *str, WORD attr) {
    short curr_x = x;
    while (*str && curr_x < g_win_w) {
        SetCell(curr_x, y, *str, attr);
        curr_x++;
        str++;
    }
}

void DrawStrCentered(short y, const wchar_t *str, WORD attr) {
    short len = (short)wcslen(str);
    short x = (g_win_w - len) / 2;
    if (x < 0) x = 0;
    DrawStr(x, y, str, attr);
}

void DrawHLine(short x, short y, short len, wchar_t ch, WORD attr) {
    for (short i = 0; i < len; i++) {
        SetCell(x + i, y, ch, attr);
    }
}

void DrawVLine(short x, short y, short len, wchar_t ch, WORD attr) {
    for (short i = 0; i < len; i++) {
        SetCell(x, y + i, ch, attr);
    }
}

void DrawBox(short x, short y, short w, short h, WORD attr) {
    if (w < 2 || h < 2) return;
    SetCell(x, y, L'┌', attr);
    SetCell(x + w - 1, y, L'┐', attr);
    SetCell(x, y + h - 1, L'└', attr);
    SetCell(x + w - 1, y + h - 1, L'┘', attr);

    DrawHLine(x + 1, y, w - 2, L'─', attr);
    DrawHLine(x + 1, y + h - 1, w - 2, L'─', attr);
    DrawVLine(x, y + 1, h - 2, L'│', attr);
    DrawVLine(x + w - 1, y + 1, h - 2, L'│', attr);
}

void Render(void) {
    // Clear screen buffer
    int total_cells = g_win_w * g_win_h;
    for (int i = 0; i < total_cells && i < MAX_BUFFER_CELLS; i++) {
        g_screen_buffer[i].Char.UnicodeChar = L' ';
        g_screen_buffer[i].Attributes = COLOR_BG_DEFAULT | FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED;
    }

    short w = g_win_w;
    short h = g_win_h;

    // 1. Draw Outer Frame & Title
    DrawBox(0, 0, w, h, COLOR_HEADER_BORDER);
    DrawStrCentered(0, L" ⚡ NEUTRO SWITCHER BROWSER v2.0 (ASM / Win32 Nativo) ", COLOR_HEADER_TITLE);

    // URL Display
    DrawStr(2, 1, L" 🌐 URL: ", COLOR_URL_LABEL);
    const wchar_t *url_display = g_has_url ? g_target_url : L"Ninguna URL proporcionada (Modo Selector)";
    wchar_t url_buf[180];
    int max_url_len = (int)(w - 18);
    if (max_url_len < 10) max_url_len = 10;
    if ((int)wcslen(url_display) > max_url_len) {
        wcsncpy(url_buf, url_display, max_url_len - 3);
        url_buf[max_url_len - 3] = L'\0';
        wcscat(url_buf, L"...");
    } else {
        wcsncpy(url_buf, url_display, 179);
    }
    wchar_t formatted_url[200];
    swprintf(formatted_url, 200, L"[ %s ]", url_buf);
    DrawStr(11, 1, formatted_url, COLOR_URL_BOX);

    // Shortcuts Hint
    DrawStr(2, 2, L" 🎯 Teclado: [↑↓←→ / Tab] Navegar | [1-9] Seleccionar | [Enter] Lanzar | [Mouse] Clic directo ", FOREGROUND_GREEN | FOREGROUND_INTENSITY);

    // Separator line under header
    DrawHLine(0, 3, w, L'─', COLOR_HEADER_BORDER);
    SetCell(0, 3, L'├', COLOR_HEADER_BORDER);
    SetCell(w - 1, 3, L'┤', COLOR_HEADER_BORDER);

    // 2. Draw Browser Cards
    for (int b_idx = 0; b_idx < g_browser_count; b_idx++) {
        ColumnLayout *col = &g_columns[b_idx];
        BrowserInfo *b = &g_browsers[b_idx];
        int is_col_selected = (b_idx == g_selected_col);
        int is_col_hovered = (g_hovered_col == b_idx);

        WORD card_color = is_col_selected ? COLOR_CARD_SELECTED : (is_col_hovered ? (FOREGROUND_GREEN | FOREGROUND_INTENSITY) : COLOR_CARD_NORMAL);
        DrawBox(col->x, col->y, col->width, col->height, card_color);

        // Header Title in card: " [1] Chrome "
        wchar_t col_hdr[64];
        swprintf(col_hdr, 64, L" [%d] %s ", b_idx + 1, b->short_name);
        WORD hdr_color = is_col_selected ? (BACKGROUND_BLUE | FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY) : (FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY);
        DrawStr(col->x + 1, col->y, col_hdr, hdr_color);

        // Default tag if default
        if (b->is_default) {
            const wchar_t *def_tag = L"[✓ DEFAULT]";
            short tag_x = col->x + col->width - (short)wcslen(def_tag) - 2;
            if (tag_x > col->x + (short)wcslen(col_hdr)) {
                DrawStr(tag_x, col->y, def_tag, COLOR_DEFAULT_TAG);
            }
        }

        // Subhead line in card: Profiles Count
        wchar_t p_cnt_str[32];
        swprintf(p_cnt_str, 32, L" Perfiles: %d ", b->profile_count);
        DrawStr(col->x + 1, col->y + 1, p_cnt_str, FOREGROUND_BLUE | FOREGROUND_GREEN);
        DrawHLine(col->x, col->y + 2, col->width, L'─', card_color);
        SetCell(col->x, col->y + 2, L'├', card_color);
        SetCell(col->x + col->width - 1, col->y + 2, L'┤', card_color);

        // Render Profiles list inside card
        int max_visible = col->height - 4;
        if (max_visible < 1) max_visible = 1;
        short item_start_y = col->y + 3;

        for (int p_idx = 0; p_idx < b->profile_count; p_idx++) {
            if (p_idx < col->scroll_offset || p_idx >= col->scroll_offset + max_visible) continue;
            short rel_y = item_start_y + (short)(p_idx - col->scroll_offset);
            int is_item_selected = is_col_selected && (p_idx == g_selected_row);
            int is_item_hovered = (g_hovered_col == b_idx && g_hovered_row == p_idx);

            WORD item_color = is_item_selected ? COLOR_ITEM_SELECTED : (is_item_hovered ? COLOR_ITEM_HOVER : COLOR_ITEM_NORMAL);
            const wchar_t *marker = is_item_selected ? L"▸ " : L"  ";

            short inner_w = col->width - 4;
            if (inner_w < 6) inner_w = 6;
            wchar_t label_trunc[128];
            if ((int)wcslen(b->profiles[p_idx].full_label) > inner_w - 2) {
                wcsncpy(label_trunc, b->profiles[p_idx].full_label, inner_w - 4);
                label_trunc[inner_w - 4] = L'\0';
                wcscat(label_trunc, L"...");
            } else {
                wcsncpy(label_trunc, b->profiles[p_idx].full_label, 127);
            }

            wchar_t line_str[160];
            swprintf(line_str, 160, L"%s%-*s", marker, inner_w, label_trunc);
            DrawStr(col->x + 1, rel_y, line_str, item_color);
        }

        // Scroll indicator if profiles exceed visible height
        if (b->profile_count > max_visible) {
            wchar_t scroll_str[32];
            int cur_end = col->scroll_offset + max_visible;
            if (cur_end > b->profile_count) cur_end = b->profile_count;
            swprintf(scroll_str, 32, L"▼ (%d/%d)", cur_end, b->profile_count);
            DrawStr(col->x + col->width - (short)wcslen(scroll_str) - 2, col->y + col->height - 1, scroll_str, FOREGROUND_GREEN);
        }
    }

    // 3. Footer Action Buttons
    short footer_sep_y = h - 4;
    DrawHLine(0, footer_sep_y, w, L'─', COLOR_HEADER_BORDER);
    SetCell(0, footer_sep_y, L'├', COLOR_HEADER_BORDER);
    SetCell(w - 1, footer_sep_y, L'┤', COLOR_HEADER_BORDER);

    for (int i = 0; i < g_button_count; i++) {
        ButtonHitbox *btn = &g_buttons[i];
        int is_hovered = (g_hovered_btn == i);
        WORD btn_color = is_hovered ? COLOR_BTN_HOVER : COLOR_BTN_NORMAL;
        DrawStr(btn->x_start, btn->y, btn->label, btn_color);
    }

    // 4. Status Message Bar
    short status_y = h - 2;
    if (g_status_msg[0] != L'\0') {
        WORD s_col = g_status_is_ok ? COLOR_STATUS_OK : COLOR_STATUS_WARN;
        wchar_t s_out[300];
        swprintf(s_out, 300, L" 📢 %s ", g_status_msg);
        DrawStr(2, status_y, s_out, s_col);
    } else {
        DrawStr(2, status_y, L" Estado: Listo | [1-9] Lanzar directo | [Enter] Abrir | [R] Asociar en Windows", FOREGROUND_BLUE | FOREGROUND_GREEN | FOREGROUND_RED);
    }

    // 5. Atomic Blit to Console
    SMALL_RECT write_region = {0, 0, w - 1, h - 1};
    COORD buf_size = {w, h};
    COORD buf_coord = {0, 0};
    WriteConsoleOutputW(g_h_stdout, g_screen_buffer, buf_size, buf_coord, &write_region);
}

// ==========================================
// INTERACTIVE EVENT LOOP (MOUSE & KEYBOARD)
// ==========================================
ActionType RunEventLoop(void) {
    INPUT_RECORD records[32];
    DWORD events_read = 0;

    CalculateLayout();
    Render();

    while (1) {
        if (!ReadConsoleInputW(g_h_stdin, records, 32, &events_read)) {
            continue;
        }

        int needs_render = 0;
        for (DWORD i = 0; i < events_read; i++) {
            INPUT_RECORD *rec = &records[i];

            if (rec->EventType == WINDOW_BUFFER_SIZE_EVENT) {
                UpdateDimensions();
                CalculateLayout();
                needs_render = 1;
            } else if (rec->EventType == KEY_EVENT) {
                KEY_EVENT_RECORD *k = &rec->Event.KeyEvent;
                if (k->bKeyDown) {
                    WORD vk = k->wVirtualKeyCode;
                    wchar_t ch = k->uChar.UnicodeChar;

                    // Numeric shortcuts (1 to 9) -> Launch corresponding browser
                    if (ch >= L'1' && ch <= L'9') {
                        int b_idx = (int)(ch - L'1');
                        if (b_idx < g_browser_count) {
                            g_selected_col = b_idx;
                            g_selected_row = 0;
                            return ACT_LAUNCH;
                        }
                    }

                    if (vk == VK_ESCAPE || ch == L'q' || ch == L'Q') {
                        return ACT_QUIT;
                    } else if (vk == VK_RETURN || vk == VK_SPACE) {
                        return ACT_LAUNCH;
                    } else if (vk == VK_LEFT) {
                        if (g_selected_col > 0) {
                            g_selected_col--;
                            if (g_selected_row >= g_browsers[g_selected_col].profile_count) {
                                g_selected_row = g_browsers[g_selected_col].profile_count - 1;
                            }
                            needs_render = 1;
                        }
                    } else if (vk == VK_RIGHT || vk == VK_TAB) {
                        if (g_selected_col + 1 < g_browser_count) {
                            g_selected_col++;
                        } else if (vk == VK_TAB) {
                            g_selected_col = 0;
                        }
                        if (g_selected_row >= g_browsers[g_selected_col].profile_count) {
                            g_selected_row = g_browsers[g_selected_col].profile_count - 1;
                        }
                        needs_render = 1;
                    } else if (vk == VK_UP) {
                        if (g_selected_row > 0) {
                            g_selected_row--;
                            ColumnLayout *col = &g_columns[g_selected_col];
                            if (g_selected_row < col->scroll_offset) {
                                col->scroll_offset = g_selected_row;
                            }
                            needs_render = 1;
                        }
                    } else if (vk == VK_DOWN) {
                        if (g_selected_row + 1 < g_browsers[g_selected_col].profile_count) {
                            g_selected_row++;
                            ColumnLayout *col = &g_columns[g_selected_col];
                            int max_vis = col->height - 4;
                            if (max_vis < 1) max_vis = 1;
                            if (g_selected_row >= col->scroll_offset + max_vis) {
                                col->scroll_offset = g_selected_row - max_vis + 1;
                            }
                            needs_render = 1;
                        }
                    } else if (ch == L'c' || ch == L'C') {
                        return ACT_COPY_URL;
                    } else if (ch == L'r' || ch == L'R') {
                        return ACT_REGISTER;
                    }
                }
            } else if (rec->EventType == MOUSE_EVENT) {
                MOUSE_EVENT_RECORD *m = &rec->Event.MouseEvent;
                short mx = m->dwMousePosition.X;
                short my = m->dwMousePosition.Y;

                // Mouse Move / Hover Handling
                if (m->dwEventFlags == MOUSE_MOVED) {
                    int new_hover_btn = -1;
                    for (int b = 0; b < g_button_count; b++) {
                        if (my == g_buttons[b].y && mx >= g_buttons[b].x_start && mx <= g_buttons[b].x_end) {
                            new_hover_btn = b;
                            break;
                        }
                    }

                    int new_hover_col = -1;
                    int new_hover_row = -1;
                    for (int c = 0; c < g_browser_count; c++) {
                        if (mx >= g_columns[c].x && mx < g_columns[c].x + g_columns[c].width &&
                            my >= g_columns[c].y && my < g_columns[c].y + g_columns[c].height) {
                            new_hover_col = c;
                            break;
                        }
                    }

                    for (int p = 0; p < g_prof_hitbox_count; p++) {
                        if (my == g_prof_hitboxes[p].y && mx >= g_prof_hitboxes[p].x_start && mx <= g_prof_hitboxes[p].x_end) {
                            new_hover_col = g_prof_hitboxes[p].browser_idx;
                            new_hover_row = g_prof_hitboxes[p].profile_idx;
                            break;
                        }
                    }

                    if (g_hovered_btn != new_hover_btn || g_hovered_col != new_hover_col || g_hovered_row != new_hover_row) {
                        g_hovered_btn = new_hover_btn;
                        g_hovered_col = new_hover_col;
                        g_hovered_row = new_hover_row;
                        needs_render = 1;
                    }
                }

                // Mouse Click Handling
                if ((m->dwButtonState & FROM_LEFT_1ST_BUTTON_PRESSED) && m->dwEventFlags == 0) {
                    // Check Button Clicks
                    for (int b = 0; b < g_button_count; b++) {
                        if (my == g_buttons[b].y && mx >= g_buttons[b].x_start && mx <= g_buttons[b].x_end) {
                            return g_buttons[b].action;
                        }
                    }

                    // Check Profile Item Clicks
                    for (int p = 0; p < g_prof_hitbox_count; p++) {
                        if (my == g_prof_hitboxes[p].y && mx >= g_prof_hitboxes[p].x_start && mx <= g_prof_hitboxes[p].x_end) {
                            g_selected_col = g_prof_hitboxes[p].browser_idx;
                            g_selected_row = g_prof_hitboxes[p].profile_idx;
                            return ACT_LAUNCH;
                        }
                    }

                    // Check Card Header Click (Select Column)
                    for (int c = 0; c < g_browser_count; c++) {
                        if (mx >= g_columns[c].x && mx < g_columns[c].x + g_columns[c].width &&
                            my >= g_columns[c].y && my < g_columns[c].y + 3) {
                            g_selected_col = c;
                            g_selected_row = 0;
                            needs_render = 1;
                            break;
                        }
                    }
                }

                // Mouse Wheel Scroll Handling
                if (m->dwEventFlags == MOUSE_WHEELED) {
                    short high_w = (short)((m->dwButtonState >> 16) & 0xFFFF);
                    int scroll_up = (high_w > 0);
                    int target_col = (g_hovered_col >= 0) ? g_hovered_col : g_selected_col;
                    if (target_col >= 0 && target_col < g_browser_count) {
                        ColumnLayout *col = &g_columns[target_col];
                        int max_vis = col->height - 4;
                        if (max_vis < 1) max_vis = 1;

                        if (scroll_up) {
                            if (col->scroll_offset > 0) {
                                col->scroll_offset--;
                                needs_render = 1;
                            }
                        } else {
                            if (col->scroll_offset + max_vis < g_browsers[target_col].profile_count) {
                                col->scroll_offset++;
                                needs_render = 1;
                            }
                        }
                    }
                }
            }
        }

        if (needs_render) {
            CalculateLayout();
            Render();
        }
    }
}

// ==========================================
// BROWSER & PROFILE DETECTION ENGINE
// ==========================================
int FileExistsW(const wchar_t *path) {
    DWORD attr = GetFileAttributesW(path);
    return (attr != INVALID_FILE_ATTRIBUTES && !(attr & FILE_ATTRIBUTE_DIRECTORY));
}

void DetectBrowsers(void) {
    g_browser_count = 0;
    wchar_t local_app[MAX_PATH];
    wchar_t prog_files[MAX_PATH];
    wchar_t prog_files_x86[MAX_PATH];
    wchar_t app_data[MAX_PATH];

    GetEnvironmentVariableW(L"LOCALAPPDATA", local_app, MAX_PATH);
    GetEnvironmentVariableW(L"ProgramFiles", prog_files, MAX_PATH);
    GetEnvironmentVariableW(L"ProgramFiles(x86)", prog_files_x86, MAX_PATH);
    GetEnvironmentVariableW(L"APPDATA", app_data, MAX_PATH);

    // Check Default Browser ProgID in Registry
    wchar_t default_prog_id[128] = {0};
    HKEY h_choice;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\Shell\\Associations\\UrlAssociations\\https\\UserChoice", 0, KEY_READ, &h_choice) == ERROR_SUCCESS) {
        DWORD cb = sizeof(default_prog_id);
        DWORD type = 0;
        RegQueryValueExW(h_choice, L"ProgId", NULL, &type, (LPBYTE)default_prog_id, &cb);
        RegCloseKey(h_choice);
    }

    // 1. Google Chrome
    wchar_t chrome_paths[3][MAX_PATH_LEN];
    swprintf(chrome_paths[0], MAX_PATH_LEN, L"%s\\Google\\Chrome\\Application\\chrome.exe", local_app);
    swprintf(chrome_paths[1], MAX_PATH_LEN, L"%s\\Google\\Chrome\\Application\\chrome.exe", prog_files);
    swprintf(chrome_paths[2], MAX_PATH_LEN, L"%s\\Google\\Chrome\\Application\\chrome.exe", prog_files_x86);

    for (int i = 0; i < 3; i++) {
        if (FileExistsW(chrome_paths[i])) {
            BrowserInfo *b = &g_browsers[g_browser_count++];
            wcsncpy(b->name, L"Google Chrome", MAX_NAME_LEN - 1);
            wcsncpy(b->short_name, L"Chrome", MAX_NAME_LEN - 1);
            wcsncpy(b->exe_path, chrome_paths[i], MAX_PATH_LEN - 1);
            b->is_default = (_wcsicmp(default_prog_id, L"ChromeHTML") == 0 || _wcsicmp(default_prog_id, L"ChromeHTM") == 0);
            b->profile_count = 0;

            wchar_t u_data[MAX_PATH_LEN];
            swprintf(u_data, MAX_PATH_LEN, L"%s\\Google\\Chrome\\User Data", local_app);
            ParseChromiumProfiles(u_data, b);
            break;
        }
    }

    // 2. Microsoft Edge
    wchar_t edge_paths[3][MAX_PATH_LEN];
    swprintf(edge_paths[0], MAX_PATH_LEN, L"%s\\Microsoft\\Edge\\Application\\msedge.exe", prog_files_x86);
    swprintf(edge_paths[1], MAX_PATH_LEN, L"%s\\Microsoft\\Edge\\Application\\msedge.exe", prog_files);
    swprintf(edge_paths[2], MAX_PATH_LEN, L"%s\\Microsoft\\Edge\\Application\\msedge.exe", local_app);

    for (int i = 0; i < 3; i++) {
        if (FileExistsW(edge_paths[i])) {
            BrowserInfo *b = &g_browsers[g_browser_count++];
            wcsncpy(b->name, L"Microsoft Edge", MAX_NAME_LEN - 1);
            wcsncpy(b->short_name, L"Edge", MAX_NAME_LEN - 1);
            wcsncpy(b->exe_path, edge_paths[i], MAX_PATH_LEN - 1);
            b->is_default = (_wcsicmp(default_prog_id, L"MSEdgeHTM") == 0 || _wcsicmp(default_prog_id, L"MSEdgeHTML") == 0);
            b->profile_count = 0;

            wchar_t u_data[MAX_PATH_LEN];
            swprintf(u_data, MAX_PATH_LEN, L"%s\\Microsoft\\Edge\\User Data", local_app);
            ParseChromiumProfiles(u_data, b);
            break;
        }
    }

    // 3. Opera Stable
    wchar_t opera_paths[3][MAX_PATH_LEN];
    swprintf(opera_paths[0], MAX_PATH_LEN, L"%s\\Programs\\Opera\\launcher.exe", local_app);
    swprintf(opera_paths[1], MAX_PATH_LEN, L"%s\\Opera\\launcher.exe", prog_files);
    wcsncpy(opera_paths[2], L"D:\\OPERA\\opera.exe", MAX_PATH_LEN - 1);

    for (int i = 0; i < 3; i++) {
        if (FileExistsW(opera_paths[i])) {
            BrowserInfo *b = &g_browsers[g_browser_count++];
            wcsncpy(b->name, L"Opera", MAX_NAME_LEN - 1);
            wcsncpy(b->short_name, L"Opera", MAX_NAME_LEN - 1);
            wcsncpy(b->exe_path, opera_paths[i], MAX_PATH_LEN - 1);
            b->is_default = (_wcsicmp(default_prog_id, L"OperaStable") == 0 || _wcsicmp(default_prog_id, L"OperaHTML") == 0);
            b->profile_count = 0;

            wchar_t u_data[MAX_PATH_LEN];
            swprintf(u_data, MAX_PATH_LEN, L"%s\\Opera Software\\Opera Stable", app_data);
            ParseChromiumProfiles(u_data, b);
            break;
        }
    }

    // 4. Opera Air / GX
    wchar_t air_paths[3][MAX_PATH_LEN];
    swprintf(air_paths[0], MAX_PATH_LEN, L"%s\\Programs\\Opera Air\\launcher.exe", local_app);
    swprintf(air_paths[1], MAX_PATH_LEN, L"%s\\Programs\\Opera Air\\opera.exe", local_app);
    swprintf(air_paths[2], MAX_PATH_LEN, L"%s\\Opera Air\\launcher.exe", prog_files);

    for (int i = 0; i < 3; i++) {
        if (FileExistsW(air_paths[i])) {
            BrowserInfo *b = &g_browsers[g_browser_count++];
            wcsncpy(b->name, L"Opera Air", MAX_NAME_LEN - 1);
            wcsncpy(b->short_name, L"Opera Air", MAX_NAME_LEN - 1);
            wcsncpy(b->exe_path, air_paths[i], MAX_PATH_LEN - 1);
            b->is_default = (_wcsicmp(default_prog_id, L"OperaAir") == 0);
            b->profile_count = 0;

            wchar_t u_data[MAX_PATH_LEN];
            swprintf(u_data, MAX_PATH_LEN, L"%s\\Opera Software\\Opera Air", app_data);
            ParseChromiumProfiles(u_data, b);
            break;
        }
    }

    // 5. Mozilla Firefox
    wchar_t ff_paths[2][MAX_PATH_LEN];
    swprintf(ff_paths[0], MAX_PATH_LEN, L"%s\\Mozilla Firefox\\firefox.exe", prog_files);
    swprintf(ff_paths[1], MAX_PATH_LEN, L"%s\\Mozilla Firefox\\firefox.exe", prog_files_x86);

    for (int i = 0; i < 2; i++) {
        if (FileExistsW(ff_paths[i])) {
            BrowserInfo *b = &g_browsers[g_browser_count++];
            wcsncpy(b->name, L"Mozilla Firefox", MAX_NAME_LEN - 1);
            wcsncpy(b->short_name, L"Firefox", MAX_NAME_LEN - 1);
            wcsncpy(b->exe_path, ff_paths[i], MAX_PATH_LEN - 1);
            b->is_default = (_wcsicmp(default_prog_id, L"FirefoxURL") == 0 || _wcsicmp(default_prog_id, L"FirefoxHTML") == 0);
            b->profile_count = 0;

            ParseFirefoxProfiles(app_data, b);
            break;
        }
    }

    // Set initial selected column to default browser if present
    for (int i = 0; i < g_browser_count; i++) {
        if (g_browsers[i].is_default) {
            g_selected_col = i;
            break;
        }
    }
}

// Fast Chromium Local State JSON parser for profiles
void ParseChromiumProfiles(const wchar_t *user_data_path, BrowserInfo *b) {
    wchar_t local_state[MAX_PATH_LEN];
    swprintf(local_state, MAX_PATH_LEN, L"%s\\Local State", user_data_path);

    FILE *f = _wfopen(local_state, L"rb");
    if (!f) {
        ProfileInfo *p = &b->profiles[b->profile_count++];
        wcsncpy(p->name, L"Perfil por defecto", MAX_NAME_LEN - 1);
        p->directory[0] = L'\0';
        wcsncpy(p->full_label, L"Perfil por defecto", MAX_NAME_LEN * 2 - 1);
        return;
    }

    fseek(f, 0, SEEK_END);
    long sz = ftell(f);
    fseek(f, 0, SEEK_SET);

    if (sz > 0 && sz < 2 * 1024 * 1024) {
        char *buf = (char *)malloc(sz + 1);
        if (buf) {
            fread(buf, 1, sz, f);
            buf[sz] = '\0';

            char *info_cache = strstr(buf, "\"info_cache\"");
            if (info_cache) {
                char *ptr = info_cache;
                while ((ptr = strstr(ptr, "\"Profile ")) != NULL || (ptr = strstr(info_cache, "\"Default\"")) != NULL) {
                    // Extract directory key
                    char key[64] = {0};
                    if (sscanf(ptr, "\"%63[^\"]\"", key) == 1) {
                        char *obj_start = strchr(ptr, '{');
                        if (obj_start) {
                            char *name_tag = strstr(obj_start, "\"name\"");
                            char prof_name[128] = {0};
                            if (name_tag) {
                                char *colon = strchr(name_tag, ':');
                                if (colon) {
                                    char *q1 = strchr(colon, '\"');
                                    if (q1) {
                                        char *q2 = strchr(q1 + 1, '\"');
                                        if (q2 && (q2 - q1 < 120)) {
                                            strncpy(prof_name, q1 + 1, q2 - q1 - 1);
                                        }
                                    }
                                }
                            }
                            if (prof_name[0] == '\0') {
                                strncpy(prof_name, key, 127);
                            }

                            if (b->profile_count < MAX_PROFILES) {
                                ProfileInfo *p = &b->profiles[b->profile_count++];
                                MultiByteToWideChar(CP_UTF8, 0, prof_name, -1, p->name, MAX_NAME_LEN);
                                MultiByteToWideChar(CP_UTF8, 0, key, -1, p->directory, MAX_NAME_LEN);
                                if (strcmp(prof_name, key) == 0) {
                                    wcsncpy(p->full_label, p->name, MAX_NAME_LEN * 2 - 1);
                                } else {
                                    swprintf(p->full_label, MAX_NAME_LEN * 2, L"%s (%s)", p->name, p->directory);
                                }
                            }
                        }
                    }
                    if (ptr == info_cache) break;
                    ptr += 9;
                }
            }
            free(buf);
        }
    }
    fclose(f);

    if (b->profile_count == 0) {
        ProfileInfo *p = &b->profiles[b->profile_count++];
        wcsncpy(p->name, L"Perfil por defecto", MAX_NAME_LEN - 1);
        p->directory[0] = L'\0';
        wcsncpy(p->full_label, L"Perfil por defecto", MAX_NAME_LEN * 2 - 1);
    }
}

// Fast Firefox profiles.ini parser
void ParseFirefoxProfiles(const wchar_t *app_data, BrowserInfo *b) {
    wchar_t ini_path[MAX_PATH_LEN];
    swprintf(ini_path, MAX_PATH_LEN, L"%s\\Mozilla\\Firefox\\profiles.ini", app_data);

    FILE *f = _wfopen(ini_path, L"r");
    if (!f) {
        ProfileInfo *p = &b->profiles[b->profile_count++];
        wcsncpy(p->name, L"Perfil por defecto", MAX_NAME_LEN - 1);
        p->directory[0] = L'\0';
        wcsncpy(p->full_label, L"Perfil por defecto", MAX_NAME_LEN * 2 - 1);
        return;
    }

    char line[512];
    char cur_name[128] = {0};
    char cur_path[256] = {0};
    int in_profile = 0;

    while (fgets(line, sizeof(line), f)) {
        char *tr = line;
        while (*tr == ' ' || *tr == '\t') tr++;
        if (tr[0] == '[') {
            if (in_profile && cur_name[0] != '\0' && b->profile_count < MAX_PROFILES) {
                ProfileInfo *p = &b->profiles[b->profile_count++];
                MultiByteToWideChar(CP_UTF8, 0, cur_name, -1, p->name, MAX_NAME_LEN);
                MultiByteToWideChar(CP_UTF8, 0, cur_path, -1, p->directory, MAX_NAME_LEN);
                wcsncpy(p->full_label, p->name, MAX_NAME_LEN * 2 - 1);
            }
            in_profile = (strncmp(tr, "[Profile", 8) == 0);
            cur_name[0] = '\0';
            cur_path[0] = '\0';
        } else if (in_profile) {
            if (strncmp(tr, "Name=", 5) == 0) {
                char *val = tr + 5;
                val[strcspn(val, "\r\n")] = '\0';
                strncpy(cur_name, val, 127);
            } else if (strncmp(tr, "Path=", 5) == 0) {
                char *val = tr + 5;
                val[strcspn(val, "\r\n")] = '\0';
                strncpy(cur_path, val, 255);
            }
        }
    }

    if (in_profile && cur_name[0] != '\0' && b->profile_count < MAX_PROFILES) {
        ProfileInfo *p = &b->profiles[b->profile_count++];
        MultiByteToWideChar(CP_UTF8, 0, cur_name, -1, p->name, MAX_NAME_LEN);
        MultiByteToWideChar(CP_UTF8, 0, cur_path, -1, p->directory, MAX_NAME_LEN);
        wcsncpy(p->full_label, p->name, MAX_NAME_LEN * 2 - 1);
    }

    fclose(f);

    if (b->profile_count == 0) {
        ProfileInfo *p = &b->profiles[b->profile_count++];
        wcsncpy(p->name, L"Perfil por defecto", MAX_NAME_LEN - 1);
        p->directory[0] = L'\0';
        wcsncpy(p->full_label, L"Perfil por defecto", MAX_NAME_LEN * 2 - 1);
    }
}

// Launch browser instance with Win32 CreateProcessW
int LaunchBrowser(int b_idx, int p_idx, const wchar_t *url) {
    if (b_idx < 0 || b_idx >= g_browser_count) return 0;
    BrowserInfo *b = &g_browsers[b_idx];

    wchar_t cmd_line[4096];
    swprintf(cmd_line, 4096, L"\"%s\"", b->exe_path);

    if (p_idx >= 0 && p_idx < b->profile_count) {
        ProfileInfo *p = &b->profiles[p_idx];
        if (p->directory[0] != L'\0') {
            if (wcscmp(b->short_name, L"Firefox") == 0) {
                wchar_t flag[256];
                swprintf(flag, 256, L" -P \"%s\"", p->name);
                wcscat(cmd_line, flag);
            } else {
                wchar_t flag[256];
                swprintf(flag, 256, L" --profile-directory=\"%s\"", p->directory);
                wcscat(cmd_line, flag);
            }
        }
    }

    if (url && url[0] != L'\0') {
        wcscat(cmd_line, L" \"");
        wcscat(cmd_line, url);
        wcscat(cmd_line, L"\"");
    }

    STARTUPINFOW si;
    ZeroMemory(&si, sizeof(si));
    si.cb = sizeof(si);
    PROCESS_INFORMATION pi;
    ZeroMemory(&pi, sizeof(pi));

    if (CreateProcessW(NULL, cmd_line, NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi)) {
        CloseHandle(pi.hProcess);
        CloseHandle(pi.hThread);
        return 1;
    }
    return 0;
}

// Copy URL to Windows Clipboard
void CopyUrlToClipboard(const wchar_t *url) {
    if (!url || url[0] == L'\0') return;
    if (OpenClipboard(NULL)) {
        EmptyClipboard();
        size_t len = wcslen(url);
        HGLOBAL h_mem = GlobalAlloc(GMEM_MOVEABLE, (len + 1) * sizeof(wchar_t));
        if (h_mem) {
            wchar_t *buf = (wchar_t *)GlobalLock(h_mem);
            if (buf) {
                wcscpy(buf, url);
                GlobalUnlock(h_mem);
                SetClipboardData(CF_UNICODETEXT, h_mem);
            }
        }
        CloseClipboard();
    }
}

// Register as default browser in Windows Registry
int RegisterDefaultBrowser(void) {
    wchar_t cur_exe[MAX_PATH];
    GetModuleFileNameW(NULL, cur_exe, MAX_PATH);

    const wchar_t *prog_id = L"NEUTROSwitcherBrowserURL";
    const wchar_t *app_key = L"NEUTROSwitcherBrowser";

    wchar_t cmd_str[MAX_PATH * 2];
    swprintf(cmd_str, MAX_PATH * 2, L"\"%s\" \"%%1\"", cur_exe);

    // 1. HKCU\Software\Classes\NEUTROSwitcherBrowserURL
    HKEY h_prog;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, L"Software\\Classes\\NEUTROSwitcherBrowserURL", 0, NULL, 0, KEY_ALL_ACCESS, NULL, &h_prog, NULL) == ERROR_SUCCESS) {
        const wchar_t *desc = L"NEUTRO Switcher Browser URL Handler";
        RegSetValueExW(h_prog, NULL, 0, REG_SZ, (const BYTE *)desc, (DWORD)((wcslen(desc) + 1) * sizeof(wchar_t)));
        RegSetValueExW(h_prog, L"URL Protocol", 0, REG_SZ, (const BYTE *)L"", sizeof(wchar_t));
        RegCloseKey(h_prog);
    }

    // 2. Shell open command
    HKEY h_cmd;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, L"Software\\Classes\\NEUTROSwitcherBrowserURL\\shell\\open\\command", 0, NULL, 0, KEY_ALL_ACCESS, NULL, &h_cmd, NULL) == ERROR_SUCCESS) {
        RegSetValueExW(h_cmd, NULL, 0, REG_SZ, (const BYTE *)cmd_str, (DWORD)((wcslen(cmd_str) + 1) * sizeof(wchar_t)));
        RegCloseKey(h_cmd);
    }

    // 3. Capabilities
    HKEY h_cap;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, L"Software\\NEUTROSwitcherBrowser\\Capabilities", 0, NULL, 0, KEY_ALL_ACCESS, NULL, &h_cap, NULL) == ERROR_SUCCESS) {
        const wchar_t *app_name = L"NEUTRO Switcher Browser";
        const wchar_t *app_desc = L"Selector de navegadores web ultrarrapido para Windows";
        RegSetValueExW(h_cap, L"ApplicationName", 0, REG_SZ, (const BYTE *)app_name, (DWORD)((wcslen(app_name) + 1) * sizeof(wchar_t)));
        RegSetValueExW(h_cap, L"ApplicationDescription", 0, REG_SZ, (const BYTE *)app_desc, (DWORD)((wcslen(app_desc) + 1) * sizeof(wchar_t)));
        RegCloseKey(h_cap);
    }

    // 4. URLAssociations
    HKEY h_url;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, L"Software\\NEUTROSwitcherBrowser\\Capabilities\\URLAssociations", 0, NULL, 0, KEY_ALL_ACCESS, NULL, &h_url, NULL) == ERROR_SUCCESS) {
        RegSetValueExW(h_url, L"http", 0, REG_SZ, (const BYTE *)prog_id, (DWORD)((wcslen(prog_id) + 1) * sizeof(wchar_t)));
        RegSetValueExW(h_url, L"https", 0, REG_SZ, (const BYTE *)prog_id, (DWORD)((wcslen(prog_id) + 1) * sizeof(wchar_t)));
        RegCloseKey(h_url);
    }

    // 5. FileAssociations
    HKEY h_file;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, L"Software\\NEUTROSwitcherBrowser\\Capabilities\\FileAssociations", 0, NULL, 0, KEY_ALL_ACCESS, NULL, &h_file, NULL) == ERROR_SUCCESS) {
        RegSetValueExW(h_file, L".html", 0, REG_SZ, (const BYTE *)prog_id, (DWORD)((wcslen(prog_id) + 1) * sizeof(wchar_t)));
        RegSetValueExW(h_file, L".htm", 0, REG_SZ, (const BYTE *)prog_id, (DWORD)((wcslen(prog_id) + 1) * sizeof(wchar_t)));
        RegCloseKey(h_file);
    }

    // 6. RegisteredApplications
    HKEY h_reg_apps;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, L"Software\\RegisteredApplications", 0, NULL, 0, KEY_ALL_ACCESS, NULL, &h_reg_apps, NULL) == ERROR_SUCCESS) {
        const wchar_t *cap_val = L"Software\\NEUTROSwitcherBrowser\\Capabilities";
        RegSetValueExW(h_reg_apps, L"NEUTRO Switcher Browser", 0, REG_SZ, (const BYTE *)cap_val, (DWORD)((wcslen(cap_val) + 1) * sizeof(wchar_t)));
        RegCloseKey(h_reg_apps);
    }

    // Open Windows Default Apps Settings
    ShellExecuteW(NULL, L"open", L"ms-settings:defaultapps", NULL, NULL, SW_SHOWNORMAL);
    return 1;
}
