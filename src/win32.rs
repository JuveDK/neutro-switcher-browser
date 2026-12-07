// Win32 API Bindings & Constants for Native Windows Console & System Integration
#![allow(dead_code, non_snake_case, non_camel_case_types)]

use std::ptr;
use std::ffi::c_void;

pub type HANDLE = *mut c_void;
pub type HWND = *mut c_void;
pub type BOOL = i32;
pub type DWORD = u32;
pub type WORD = u16;
pub type WCHAR = u16;
pub type LPWSTR = *mut u16;
pub type LPCWSTR = *const u16;
pub type HKEY = *mut c_void;
pub type LSTATUS = i32;
pub type HGLOBAL = *mut c_void;
pub type UINT = u32;

pub const TRUE: BOOL = 1;
pub const FALSE: BOOL = 0;
pub const INVALID_HANDLE_VALUE: HANDLE = -1isize as HANDLE;

// Console Standard Handles
pub const STD_INPUT_HANDLE: DWORD = -10i32 as DWORD;
pub const STD_OUTPUT_HANDLE: DWORD = -11i32 as DWORD;
pub const STD_ERROR_HANDLE: DWORD = -12i32 as DWORD;

// Console Modes
pub const ENABLE_PROCESSED_INPUT: DWORD = 0x0001;
pub const ENABLE_LINE_INPUT: DWORD = 0x0002;
pub const ENABLE_ECHO_INPUT: DWORD = 0x0004;
pub const ENABLE_WINDOW_INPUT: DWORD = 0x0008;
pub const ENABLE_MOUSE_INPUT: DWORD = 0x0010;
pub const ENABLE_INSERT_MODE: DWORD = 0x0020;
pub const ENABLE_QUICK_EDIT_MODE: DWORD = 0x0040;
pub const ENABLE_EXTENDED_FLAGS: DWORD = 0x0080;
pub const ENABLE_AUTO_POSITION: DWORD = 0x0100;
pub const ENABLE_VIRTUAL_TERMINAL_INPUT: DWORD = 0x0200;

pub const ENABLE_PROCESSED_OUTPUT: DWORD = 0x0001;
pub const ENABLE_WRAP_AT_EOL_OUTPUT: DWORD = 0x0002;
pub const ENABLE_VIRTUAL_TERMINAL_PROCESSING: DWORD = 0x0004;
pub const DISABLE_NEWLINE_AUTO_RETURN: DWORD = 0x0008;
pub const ENABLE_LVB_GRID_WORLDWIDE: DWORD = 0x0010;

// Console Event Types
pub const KEY_EVENT: WORD = 0x0001;
pub const MOUSE_EVENT: WORD = 0x0002;
pub const WINDOW_BUFFER_SIZE_EVENT: WORD = 0x0004;
pub const MENU_EVENT: WORD = 0x0008;
pub const FOCUS_EVENT: WORD = 0x0010;

// Mouse Button Flags
pub const FROM_LEFT_1ST_BUTTON_PRESSED: DWORD = 0x0001;
pub const RIGHTMOST_BUTTON_PRESSED: DWORD = 0x0002;
pub const FROM_LEFT_2ND_BUTTON_PRESSED: DWORD = 0x0004;

// Mouse Event Flags
pub const MOUSE_MOVED: DWORD = 0x0001;
pub const DOUBLE_CLICK: DWORD = 0x0002;
pub const MOUSE_WHEELED: DWORD = 0x0004;
pub const MOUSE_HWHEELED: DWORD = 0x0008;

// Console Text Attributes (Colors)
pub const FOREGROUND_BLUE: WORD = 0x0001;
pub const FOREGROUND_GREEN: WORD = 0x0002;
pub const FOREGROUND_RED: WORD = 0x0004;
pub const FOREGROUND_INTENSITY: WORD = 0x0008;
pub const BACKGROUND_BLUE: WORD = 0x0010;
pub const BACKGROUND_GREEN: WORD = 0x0020;
pub const BACKGROUND_RED: WORD = 0x0040;
pub const BACKGROUND_INTENSITY: WORD = 0x0080;

// Virtual Keys
pub const VK_RETURN: WORD = 0x0D;
pub const VK_ESCAPE: WORD = 0x1B;
pub const VK_SPACE: WORD = 0x20;
pub const VK_PRIOR: WORD = 0x21; // Page Up
pub const VK_NEXT: WORD = 0x22;  // Page Down
pub const VK_END: WORD = 0x23;
pub const VK_HOME: WORD = 0x24;
pub const VK_LEFT: WORD = 0x25;
pub const VK_UP: WORD = 0x26;
pub const VK_RIGHT: WORD = 0x27;
pub const VK_DOWN: WORD = 0x28;
pub const VK_TAB: WORD = 0x09;
pub const VK_BACK: WORD = 0x08;
pub const VK_F5: WORD = 0x74;

// Registry Keys
pub const HKEY_CLASSES_ROOT: HKEY = 0x80000000u32 as isize as HKEY;
pub const HKEY_CURRENT_USER: HKEY = 0x80000001u32 as isize as HKEY;
pub const HKEY_LOCAL_MACHINE: HKEY = 0x80000002u32 as isize as HKEY;

pub const KEY_READ: DWORD = 0x20019;
pub const KEY_WRITE: DWORD = 0x20006;
pub const KEY_ALL_ACCESS: DWORD = 0xF003F;

pub const REG_SZ: DWORD = 1;
pub const REG_EXPAND_SZ: DWORD = 2;
pub const REG_DWORD: DWORD = 4;

// Clipboard
pub const CF_UNICODETEXT: UINT = 13;
pub const GMEM_MOVEABLE: UINT = 0x0002;

#[repr(C)]
#[derive(Copy, Clone, Default, Debug)]
pub struct COORD {
    pub X: i16,
    pub Y: i16,
}

#[repr(C)]
#[derive(Copy, Clone, Default, Debug)]
pub struct SMALL_RECT {
    pub Left: i16,
    pub Top: i16,
    pub Right: i16,
    pub Bottom: i16,
}

#[repr(C)]
#[derive(Copy, Clone, Default, Debug)]
pub struct CONSOLE_SCREEN_BUFFER_INFO {
    pub dwSize: COORD,
    pub dwCursorPosition: COORD,
    pub wAttributes: WORD,
    pub srWindow: SMALL_RECT,
    pub dwMaximumWindowSize: COORD,
}

#[repr(C)]
#[derive(Copy, Clone)]
pub union CHAR_UNION {
    pub UnicodeChar: WCHAR,
    pub AsciiChar: u8,
}

#[repr(C)]
#[derive(Copy, Clone)]
pub struct CHAR_INFO {
    pub Char: CHAR_UNION,
    pub Attributes: WORD,
}

impl Default for CHAR_INFO {
    fn default() -> Self {
        CHAR_INFO {
            Char: CHAR_UNION { UnicodeChar: 0 },
            Attributes: 0,
        }
    }
}

#[repr(C)]
#[derive(Copy, Clone, Debug)]
pub struct KEY_EVENT_RECORD {
    pub bKeyDown: BOOL,
    pub wRepeatCount: WORD,
    pub wVirtualKeyCode: WORD,
    pub wVirtualScanCode: WORD,
    pub uChar: CHAR_UNION_KEY,
    pub dwControlKeyState: DWORD,
}

#[repr(C)]
#[derive(Copy, Clone)]
pub union CHAR_UNION_KEY {
    pub UnicodeChar: WCHAR,
    pub AsciiChar: u8,
}

impl std::fmt::Debug for CHAR_UNION_KEY {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{}", unsafe { self.UnicodeChar })
    }
}

#[repr(C)]
#[derive(Copy, Clone, Debug)]
pub struct MOUSE_EVENT_RECORD {
    pub dwMousePosition: COORD,
    pub dwButtonState: DWORD,
    pub dwControlKeyState: DWORD,
    pub dwEventFlags: DWORD,
}

#[repr(C)]
#[derive(Copy, Clone, Debug)]
pub struct WINDOW_BUFFER_SIZE_RECORD {
    pub dwSize: COORD,
}

#[repr(C)]
#[derive(Copy, Clone, Debug)]
pub struct MENU_EVENT_RECORD {
    pub dwCommandId: DWORD,
}

#[repr(C)]
#[derive(Copy, Clone, Debug)]
pub struct FOCUS_EVENT_RECORD {
    pub bSetFocus: BOOL,
}

#[repr(C)]
#[derive(Copy, Clone)]
pub union EVENT_UNION {
    pub KeyEvent: KEY_EVENT_RECORD,
    pub MouseEvent: MOUSE_EVENT_RECORD,
    pub WindowBufferSizeEvent: WINDOW_BUFFER_SIZE_RECORD,
    pub MenuEvent: MENU_EVENT_RECORD,
    pub FocusEvent: FOCUS_EVENT_RECORD,
}

#[repr(C)]
#[derive(Copy, Clone)]
pub struct INPUT_RECORD {
    pub EventType: WORD,
    pub Event: EVENT_UNION,
}

#[repr(C)]
#[derive(Copy, Clone, Default)]
pub struct CONSOLE_CURSOR_INFO {
    pub dwSize: DWORD,
    pub bVisible: BOOL,
}

#[repr(C)]
pub struct STARTUPINFOW {
    pub cb: DWORD,
    pub lpReserved: LPWSTR,
    pub lpDesktop: LPWSTR,
    pub lpTitle: LPWSTR,
    pub dwX: DWORD,
    pub dwY: DWORD,
    pub dwXSize: DWORD,
    pub dwYSize: DWORD,
    pub dwXCountChars: DWORD,
    pub dwYCountChars: DWORD,
    pub dwFillAttribute: DWORD,
    pub dwFlags: DWORD,
    pub wShowWindow: WORD,
    pub cbReserved2: WORD,
    pub lpReserved2: *mut u8,
    pub hStdInput: HANDLE,
    pub hStdOutput: HANDLE,
    pub hStdError: HANDLE,
}

#[repr(C)]
pub struct PROCESS_INFORMATION {
    pub hProcess: HANDLE,
    pub hThread: HANDLE,
    pub dwProcessId: DWORD,
    pub dwThreadId: DWORD,
}

// kernel32 + user32 (linked automatically by Rust on Windows)
extern "system" {
    pub fn GetStdHandle(nStdHandle: DWORD) -> HANDLE;
    pub fn GetConsoleMode(hConsoleHandle: HANDLE, lpMode: *mut DWORD) -> BOOL;
    pub fn SetConsoleMode(hConsoleHandle: HANDLE, dwMode: DWORD) -> BOOL;
    pub fn GetConsoleScreenBufferInfo(hConsoleOutput: HANDLE, lpConsoleScreenBufferInfo: *mut CONSOLE_SCREEN_BUFFER_INFO) -> BOOL;
    pub fn ReadConsoleInputW(hConsoleInput: HANDLE, lpBuffer: *mut INPUT_RECORD, nLength: DWORD, lpNumberOfEventsRead: *mut DWORD) -> BOOL;
    pub fn PeekConsoleInputW(hConsoleInput: HANDLE, lpBuffer: *mut INPUT_RECORD, nLength: DWORD, lpNumberOfEventsRead: *mut DWORD) -> BOOL;
    pub fn WriteConsoleOutputW(
        hConsoleOutput: HANDLE,
        lpBuffer: *const CHAR_INFO,
        dwBufferSize: COORD,
        dwBufferCoord: COORD,
        lpWriteRegion: *mut SMALL_RECT,
    ) -> BOOL;
    pub fn SetConsoleCursorInfo(hConsoleOutput: HANDLE, lpConsoleCursorInfo: *const CONSOLE_CURSOR_INFO) -> BOOL;
    pub fn SetConsoleTitleW(lpConsoleTitle: LPCWSTR) -> BOOL;
    pub fn GetConsoleWindow() -> HWND;
    pub fn ShowWindow(hWnd: HWND, nCmdShow: i32) -> BOOL;
    pub fn CreateProcessW(
        lpApplicationName: LPCWSTR,
        lpCommandLine: LPWSTR,
        lpProcessAttributes: *mut c_void,
        lpThreadAttributes: *mut c_void,
        bInheritHandles: BOOL,
        dwCreationFlags: DWORD,
        lpEnvironment: *mut c_void,
        lpCurrentDirectory: LPCWSTR,
        lpStartupInfo: *mut STARTUPINFOW,
        lpProcessInformation: *mut PROCESS_INFORMATION,
    ) -> BOOL;
    pub fn CloseHandle(hObject: HANDLE) -> BOOL;
    pub fn OpenClipboard(hWndNewOwner: HWND) -> BOOL;
    pub fn CloseClipboard() -> BOOL;
    pub fn EmptyClipboard() -> BOOL;
    pub fn SetClipboardData(uFormat: UINT, hMem: HANDLE) -> HANDLE;
    pub fn GlobalAlloc(uFlags: UINT, dwBytes: usize) -> HGLOBAL;
    pub fn GlobalLock(hMem: HGLOBAL) -> *mut c_void;
    pub fn GlobalUnlock(hMem: HGLOBAL) -> BOOL;
}

// advapi32 — Registry functions
#[link(name = "advapi32")]
extern "system" {
    pub fn RegOpenKeyExW(hKey: HKEY, lpSubKey: LPCWSTR, ulOptions: DWORD, samDesired: DWORD, phkResult: *mut HKEY) -> LSTATUS;
    pub fn RegQueryValueExW(hKey: HKEY, lpValueName: LPCWSTR, lpReserved: *mut DWORD, lpType: *mut DWORD, lpData: *mut u8, lpcbData: *mut DWORD) -> LSTATUS;
    pub fn RegCreateKeyExW(
        hKey: HKEY,
        lpSubKey: LPCWSTR,
        Reserved: DWORD,
        lpClass: LPWSTR,
        dwOptions: DWORD,
        samDesired: DWORD,
        lpSecurityAttributes: *mut c_void,
        phkResult: *mut HKEY,
        lpdwDisposition: *mut DWORD,
    ) -> LSTATUS;
    pub fn RegSetValueExW(hKey: HKEY, lpValueName: LPCWSTR, Reserved: DWORD, dwType: DWORD, lpData: *const u8, cbData: DWORD) -> LSTATUS;
    pub fn RegCloseKey(hKey: HKEY) -> LSTATUS;
}

// shell32 — ShellExecuteW & AppUserModelID
#[link(name = "shell32")]
extern "system" {
    pub fn ShellExecuteW(
        hwnd: HWND,
        lpOperation: LPCWSTR,
        lpFile: LPCWSTR,
        lpParameters: LPCWSTR,
        lpDirectory: LPCWSTR,
        nShowCmd: i32,
    ) -> usize;
    pub fn SetCurrentProcessExplicitAppUserModelID(AppID: LPCWSTR) -> i32;
}

pub type LPARAM = isize;
pub type WPARAM = usize;
pub type LRESULT = isize;
pub type HINSTANCE = *mut c_void;

pub const IMAGE_ICON: UINT = 1;
pub const LR_LOADFROMFILE: UINT = 0x0010;
pub const LR_DEFAULTSIZE: UINT = 0x0040;
pub const WM_SETICON: UINT = 0x0080;
pub const ICON_SMALL: WPARAM = 0;
pub const ICON_BIG: WPARAM = 1;

// user32 — Window & Icon functions
#[link(name = "user32")]
extern "system" {
    pub fn SendMessageW(hWnd: HWND, Msg: UINT, wParam: WPARAM, lParam: LPARAM) -> LRESULT;
    pub fn LoadImageW(
        hInst: HINSTANCE,
        name: LPCWSTR,
        type_: UINT,
        cx: i32,
        cy: i32,
        fuLoad: UINT,
    ) -> HANDLE;
}

// Embedded icon bytes (fallback if logo.ico is not found on disk)
const EMBEDDED_ICON: &[u8] = include_bytes!("../logo.ico");

/// Set the window icon (title bar, taskbar, Alt+Tab) for the console window
pub fn set_console_icon() {
    let app_id = to_wide_null("NEUTRO.Switcher.Browser.v2");
    unsafe {
        SetCurrentProcessExplicitAppUserModelID(app_id.as_ptr());
    }

    let hwnd = unsafe { GetConsoleWindow() };
    if hwnd.is_null() {
        return;
    }

    // Try finding logo.ico next to current exe or in current dir
    let mut icon_path = None;
    if let Ok(exe) = std::env::current_exe() {
        if let Some(parent) = exe.parent() {
            let candidate = parent.join("logo.ico");
            if candidate.is_file() {
                icon_path = Some(candidate);
            }
        }
    }

    if icon_path.is_none() {
        let candidate = std::path::PathBuf::from("logo.ico");
        if candidate.is_file() {
            icon_path = Some(candidate);
        }
    }

    // Fallback: write embedded icon bytes to %TEMP%
    if icon_path.is_none() {
        let temp_ico = std::env::temp_dir().join("neutro_switcher_logo.ico");
        if std::fs::write(&temp_ico, EMBEDDED_ICON).is_ok() {
            icon_path = Some(temp_ico);
        }
    }

    if let Some(path) = icon_path {
        if let Some(path_str) = path.to_str() {
            let path_wide = to_wide_null(path_str);
            unsafe {
                let h_icon_small = LoadImageW(
                    ptr::null_mut(),
                    path_wide.as_ptr(),
                    IMAGE_ICON,
                    16,
                    16,
                    LR_LOADFROMFILE,
                );
                let h_icon_big = LoadImageW(
                    ptr::null_mut(),
                    path_wide.as_ptr(),
                    IMAGE_ICON,
                    32,
                    32,
                    LR_LOADFROMFILE,
                );

                if !h_icon_small.is_null() {
                    SendMessageW(hwnd, WM_SETICON, ICON_SMALL, h_icon_small as isize);
                }
                if !h_icon_big.is_null() {
                    SendMessageW(hwnd, WM_SETICON, ICON_BIG, h_icon_big as isize);
                }
            }
        }
    }
}

// Helpers for wide strings
pub fn to_wide_null(s: &str) -> Vec<u16> {
    s.encode_utf16().chain(std::iter::once(0)).collect()
}

pub fn copy_to_clipboard(text: &str) -> bool {
    let wide = to_wide_null(text);
    let bytes_len = wide.len() * 2;
    unsafe {
        if OpenClipboard(ptr::null_mut()) == 0 {
            return false;
        }
        EmptyClipboard();
        let h_mem = GlobalAlloc(GMEM_MOVEABLE, bytes_len);
        if h_mem.is_null() {
            CloseClipboard();
            return false;
        }
        let ptr = GlobalLock(h_mem) as *mut u16;
        if ptr.is_null() {
            CloseClipboard();
            return false;
        }
        ptr::copy_nonoverlapping(wide.as_ptr(), ptr, wide.len());
        GlobalUnlock(h_mem);
        SetClipboardData(CF_UNICODETEXT, h_mem);
        CloseClipboard();
        true
    }
}
