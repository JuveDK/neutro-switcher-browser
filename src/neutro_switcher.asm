; ==============================================================================
; NEUTRO SWITCHER BROWSER v2.0
; FASM x86 Win32 — TUI Nativa con Extracción Completa de Perfiles Reales
; ==============================================================================

format PE console 4.0
entry start

; ---- Constantes de Estructura ----
MAX_BROWSERS      = 8
MAX_PROFILES      = 16
SIZEOF_PROFILE    = 128      ; 64 bytes DirName (UTF-16) + 64 bytes DisplayName (UTF-16)
PROF_DIRNAME      = 0
PROF_DISPNAME     = 64

SIZEOF_BROWSER    = 4096
BROWSER_NAME      = 0
BROWSER_PATH      = 256
BROWSER_IS_DEF    = 512
BROWSER_PROF_CNT  = 516
BROWSER_PROFILES  = 520

MAX_CELLS         = 160 * 60
JSON_BUF_SIZE     = 262144   ; 256 KB buffer

; ---- Teclas ----
VK_LEFT    = 25h
VK_UP      = 26h
VK_RIGHT   = 27h
VK_DOWN    = 28h
VK_RETURN  = 0Dh
VK_ESCAPE  = 1Bh
VK_SPACE   = 20h
VK_TAB     = 09h

; ---- Consola ----
STD_INPUT_HANDLE  = -10
STD_OUTPUT_HANDLE = -11
ENABLE_MOUSE_INPUT     = 0010h
ENABLE_WINDOW_INPUT    = 0008h
ENABLE_EXTENDED_FLAGS  = 0080h
ENABLE_QUICK_EDIT_MODE = 0040h
KEY_EVENT    = 1
MOUSE_EVENT  = 2
RESIZE_EVENT = 4

; ---- Colores ----
COL_NORMAL     = 0007h  ; Gris claro sobre negro
COL_TITLE      = 000Eh  ; Amarillo sobre negro
COL_BORDER     = 000Bh  ; Cyan sobre negro
COL_BORDER_SEL = 000Fh  ; Blanco brillante sobre negro
COL_SELECTED   = 001Fh  ; Blanco brillante sobre azul
COL_GREEN      = 000Ah  ; Verde brillante
COL_AMBER      = 0006h  ; Amarillo oscuro
COL_URL        = 001Eh  ; Amarillo sobre azul
COL_HOVER      = 00CFh  ; Blanco sobre rojo
COL_PROF_SEL   = 003Fh  ; Blanco sobre cyan oscuro
COL_PROF_NORM  = 0007h  ; Gris sobre negro

; ==============================================================================
; CODIGO
; ==============================================================================
section '.text' code readable executable

start:
    push  ebp
    mov   ebp, esp
    sub   esp, 64

    ; ---- 1. Parseo de argumentos ----
    call  [GetCommandLineW]
    test  eax, eax
    jz    .no_args
    mov   [p_cmdline], eax

    push  argc
    push  eax
    call  [CommandLineToArgvW]
    test  eax, eax
    jz    .no_args
    mov   [p_argv], eax

    cmp   dword [argc], 1
    jle   .no_args

    mov   esi, [p_argv]
    test  esi, esi
    jz    .no_args
    mov   esi, [esi+4]
    test  esi, esi
    jz    .no_args

    ; Chequear --register
    push  sz_arg_register
    push  esi
    call  StrCmpIW
    test  eax, eax
    jz    .do_register

    ; Chequear --help
    push  sz_arg_help
    push  esi
    call  StrCmpIW
    test  eax, eax
    jz    .do_help

    ; Guardar URL
    movzx eax, word [esi]
    cmp   eax, '"'
    jne   .url_copy
    add   esi, 2
.url_copy:
    push  esi
    push  sz_url_buf
    call  StrCpyW

    push  sz_url_buf
    call  StrLenW
    test  eax, eax
    jz    .url_done
    dec   eax
    movzx edx, word [sz_url_buf + eax*2]
    cmp   edx, '"'
    jne   .url_done
    mov   word [sz_url_buf + eax*2], 0
.url_done:
    mov   [has_url], 1

.no_args:
    ; ---- 2. Detectar exploradores y perfiles reales ----
    call  DetectBrowsers
    cmp   [browser_count], 0
    jne   .setup_console
    call  AddFallbackBrowser

.setup_console:
    ; ---- 3. Inicializar consola ----
    call  InitConsole

    call  UpdateDimensions
    call  CalcLayout
    call  Render

    ; ---- 4. Bucle de eventos ----
.event_loop:
    push  events_read
    push  32
    push  input_buf
    push  [h_stdin]
    call  [ReadConsoleInputW]
    test  eax, eax
    jz    .do_sleep

    mov   ecx, [events_read]
    test  ecx, ecx
    jz    .do_sleep

    mov   esi, input_buf
.proc_events:
    push  ecx
    movzx eax, word [esi]

    cmp   eax, RESIZE_EVENT
    je    .ev_resize
    cmp   eax, KEY_EVENT
    je    .ev_key
    cmp   eax, MOUSE_EVENT
    je    .ev_mouse
    jmp   .next_ev

.do_sleep:
    push  25
    call  [Sleep]
    jmp   .event_loop

; ---- Evento: Resize ----
.ev_resize:
    call  UpdateDimensions
    call  CalcLayout
    call  Render
    jmp   .next_ev

; ---- Evento: Teclado ----
.ev_key:
    cmp   dword [esi+4], 0   ; bKeyDown
    je    .next_ev
    movzx eax, word [esi+10] ; VirtualKeyCode
    movzx edx, word [esi+14] ; UnicodeChar

    ; Teclas 1..9 (Lanzamiento directo de un toque)
    cmp   edx, '1'
    jl    .chk_vk
    cmp   edx, '9'
    jg    .chk_vk
    sub   edx, '1'
    cmp   edx, [browser_count]
    jge   .chk_vk
    mov   [sel_col], edx
    mov   [sel_row], 0
    pop   ecx
    jmp   .launch

.chk_vk:
    cmp   eax, VK_ESCAPE
    je    .quit_loop
    cmp   edx, 'q'
    je    .quit_loop
    cmp   edx, 'Q'
    je    .quit_loop

    cmp   eax, VK_RETURN
    je    .key_enter
    cmp   eax, VK_SPACE
    je    .key_enter

    cmp   eax, VK_LEFT
    je    .key_left
    cmp   eax, VK_RIGHT
    je    .key_right
    cmp   eax, VK_TAB
    je    .key_tab
    cmp   eax, VK_UP
    je    .key_up
    cmp   eax, VK_DOWN
    je    .key_down

    cmp   edx, 'c'
    je    .key_copy
    cmp   edx, 'C'
    je    .key_copy
    cmp   edx, 'r'
    je    .key_reg
    cmp   edx, 'R'
    je    .key_reg
    jmp   .next_ev

.key_enter:
    pop   ecx
    jmp   .launch

.key_left:
    cmp   [sel_col], 0
    jle   .next_ev
    dec   [sel_col]
    mov   [sel_row], 0
    call  Render
    jmp   .next_ev

.key_right:
    mov   eax, [browser_count]
    dec   eax
    cmp   [sel_col], eax
    jge   .next_ev
    inc   [sel_col]
    mov   [sel_row], 0
    call  Render
    jmp   .next_ev

.key_tab:
    inc   [sel_col]
    mov   eax, [sel_col]
    cmp   eax, [browser_count]
    jl    .tab_ok
    mov   [sel_col], 0
.tab_ok:
    mov   [sel_row], 0
    call  Render
    jmp   .next_ev

.key_up:
    cmp   [sel_row], 0
    jle   .next_ev
    dec   [sel_row]
    call  Render
    jmp   .next_ev

.key_down:
    mov   eax, [sel_col]
    imul  eax, SIZEOF_BROWSER
    mov   ecx, dword [browsers + eax + BROWSER_PROF_CNT]
    dec   ecx
    cmp   [sel_row], ecx
    jge   .next_ev
    inc   [sel_row]
    call  Render
    jmp   .next_ev

.key_copy:
    call  CopyUrl
    push  sz_st_copied
    push  sz_status
    call  StrCpyW
    call  Render
    jmp   .next_ev

.key_reg:
    call  RegisterBrowser
    push  sz_st_registered
    push  sz_status
    call  StrCpyW
    call  Render
    jmp   .next_ev

; ---- Evento: Mouse ----
.ev_mouse:
    movsx eax, word [esi+4]   ; Mouse X
    movsx edx, word [esi+6]   ; Mouse Y
    mov   ebx, [esi+16]       ; dwEventFlags
    mov   edi, [esi+8]        ; dwButtonState

    cmp   ebx, 1              ; MOUSE_MOVED
    je    .mouse_move
    cmp   ebx, 0              ; Click
    jne   .next_ev

    test  edi, 1              ; Solo boton izquierdo
    jz    .next_ev

    ; Botones de accion (fila win_h - 3)
    mov   ecx, [win_h]
    sub   ecx, 3
    cmp   edx, ecx
    jne   .check_cards_click

    cmp   eax, 2
    jl    .next_ev
    cmp   eax, 24
    jle   .btn_launch
    cmp   eax, 26
    jl    .next_ev
    cmp   eax, 48
    jle   .btn_copy_click
    cmp   eax, 50
    jl    .next_ev
    cmp   eax, 76
    jle   .btn_reg_click
    cmp   eax, 78
    jl    .next_ev
    cmp   eax, 96
    jle   .quit_loop
    jmp   .next_ev

.btn_launch:
    pop   ecx
    jmp   .launch

.btn_copy_click:
    call  CopyUrl
    push  sz_st_copied
    push  sz_status
    call  StrCpyW
    call  Render
    jmp   .next_ev

.btn_reg_click:
    call  RegisterBrowser
    push  sz_st_registered
    push  sz_status
    call  StrCpyW
    call  Render
    jmp   .next_ev

.check_cards_click:
    cmp   edx, 5
    jl    .next_ev
    mov   ecx, [win_h]
    sub   ecx, 6
    cmp   edx, ecx
    jg    .next_ev

    ; Identificar columna
    xor   ecx, ecx
.mcc_loop:
    cmp   ecx, [browser_count]
    jge   .next_ev
    mov   ebx, ecx
    imul  ebx, 4
    mov   edi, [col_x + ebx]
    mov   ebx, [col_w + ebx]
    add   ebx, edi
    cmp   eax, edi
    jl    .mcc_next
    cmp   eax, ebx
    jg    .mcc_next

    ; Columna seleccionada
    mov   [sel_col], ecx

    ; Si el click cayo en una fila de perfil (y >= 8)
    cmp   edx, 8
    jl    .mcc_launch_def
    mov   eax, edx
    sub   eax, 8
    mov   ebx, ecx
    imul  ebx, SIZEOF_BROWSER
    cmp   eax, dword [browsers + ebx + BROWSER_PROF_CNT]
    jge   .mcc_launch_def
    mov   [sel_row], eax
    pop   ecx
    jmp   .launch

.mcc_launch_def:
    mov   [sel_row], 0
    pop   ecx
    jmp   .launch

.mcc_next:
    inc   ecx
    jmp   .mcc_loop

.mouse_move:
    mov   [hov_btn], -1
    mov   ecx, [win_h]
    sub   ecx, 3
    cmp   edx, ecx
    jne   .mouse_move_done

    cmp   eax, 2
    jl    .mouse_move_done
    cmp   eax, 24
    jle   .hov0
    cmp   eax, 26
    jl    .mouse_move_done
    cmp   eax, 48
    jle   .hov1
    cmp   eax, 50
    jl    .mouse_move_done
    cmp   eax, 76
    jle   .hov2
    cmp   eax, 78
    jl    .mouse_move_done
    cmp   eax, 96
    jle   .hov3
    jmp   .mouse_move_done

.hov0: mov [hov_btn], 0
    jmp .mouse_move_done
.hov1: mov [hov_btn], 1
    jmp .mouse_move_done
.hov2: mov [hov_btn], 2
    jmp .mouse_move_done
.hov3: mov [hov_btn], 3

.mouse_move_done:
    call  Render
    jmp   .next_ev

.next_ev:
    add   esi, 20
    pop   ecx
    dec   ecx
    jnz   .proc_events
    jmp   .event_loop

; ---- Lanzamiento ----
.launch:
    call  RestoreConsole
    call  LaunchBrowser
    jmp   .exit

; ---- --register ----
.do_register:
    call  RegisterBrowser
    push  sz_app_title
    push  sz_msg_registered
    push  0
    call  [MessageBoxW]
    jmp   .exit

; ---- --help ----
.do_help:
    push  sz_app_title
    push  sz_msg_help
    push  0
    call  [MessageBoxW]
    jmp   .exit

.quit_loop:
    pop   ecx
    call  RestoreConsole

.exit:
    push  0
    call  [ExitProcess]

; ==============================================================================
; CONSOLA
; ==============================================================================
InitConsole:
    push  STD_OUTPUT_HANDLE
    call  [GetStdHandle]
    mov   [h_stdout], eax

    push  STD_INPUT_HANDLE
    call  [GetStdHandle]
    mov   [h_stdin], eax

    cmp   [h_stdout], -1
    je    .alloc
    cmp   [h_stdout], 0
    jne   .ok

.alloc:
    call  [AllocConsole]
    push  STD_OUTPUT_HANDLE
    call  [GetStdHandle]
    mov   [h_stdout], eax
    push  STD_INPUT_HANDLE
    call  [GetStdHandle]
    mov   [h_stdin], eax

.ok:
    push  orig_in_mode
    push  [h_stdin]
    call  [GetConsoleMode]

    push  orig_out_mode
    push  [h_stdout]
    call  [GetConsoleMode]

    mov   eax, [orig_in_mode]
    or    eax, ENABLE_MOUSE_INPUT or ENABLE_WINDOW_INPUT or ENABLE_EXTENDED_FLAGS
    and   eax, not ENABLE_QUICK_EDIT_MODE
    push  eax
    push  [h_stdin]
    call  [SetConsoleMode]

    mov   [ci_size], 1
    mov   [ci_vis],  0
    push  cursor_info
    push  [h_stdout]
    call  [SetConsoleCursorInfo]

    push  sz_tui_title
    call  [SetConsoleTitleW]
    ret

RestoreConsole:
    cmp   [h_stdin], 0
    jz    .ret
    push  [orig_in_mode]
    push  [h_stdin]
    call  [SetConsoleMode]
    push  [orig_out_mode]
    push  [h_stdout]
    call  [SetConsoleMode]
    mov   [ci_size], 25
    mov   [ci_vis],  1
    push  cursor_info
    push  [h_stdout]
    call  [SetConsoleCursorInfo]
.ret:
    ret

UpdateDimensions:
    push  csbi
    push  [h_stdout]
    call  [GetConsoleScreenBufferInfo]
    test  eax, eax
    jz    .defaults

    movsx eax, word [csbi_wr]
    sub   ax,  word [csbi_wl]
    inc   ax
    cmp   ax, 75
    jge   .w_ok
    mov   ax, 75
.w_ok:
    mov   [win_w], eax

    movsx eax, word [csbi_wb]
    sub   ax,  word [csbi_wt]
    inc   ax
    cmp   ax, 20
    jge   .h_ok
    mov   ax, 20
.h_ok:
    mov   [win_h], eax
    ret

.defaults:
    mov   [win_w], 100
    mov   [win_h], 28
    ret

CalcLayout:
    mov   eax, [browser_count]
    test  eax, eax
    jz    .done

    mov   ecx, [win_w]
    sub   ecx, 4
    mov   edx, [browser_count]
    dec   edx
    sub   ecx, edx

    mov   eax, ecx
    cdq
    idiv  [browser_count]
    mov   ebx, eax
    mov   [layout_rem], edx

    mov   eax, [win_h]
    sub   eax, 11
    cmp   eax, 10
    jge   .h_ok2
    mov   eax, 10
.h_ok2:
    mov   [layout_h], eax

    mov   edi, 2
    xor   ecx, ecx
.loop:
    cmp   ecx, [browser_count]
    jge   .done

    mov   eax, ecx
    imul  eax, 4
    mov   [col_x + eax], edi
    mov   [col_y + eax], 5

    mov   edx, [layout_h]
    mov   [col_h + eax], edx

    mov   edx, ebx
    cmp   ecx, [layout_rem]
    jge   .no_extra
    inc   edx
.no_extra:
    mov   [col_w + eax], edx

    add   edi, edx
    inc   edi

    inc   ecx
    jmp   .loop
.done:
    ret

; ==============================================================================
; RENDERIZADOR TUI
; ==============================================================================
Render:
    push  ebp
    mov   ebp, esp
    push  ebx
    push  esi
    push  edi

    ; Limpiar buffer de pantalla
    mov   edi, scr_buf
    mov   ecx, MAX_CELLS
.clr:
    mov   word [edi], ' '
    mov   word [edi+2], COL_NORMAL
    add   edi, 4
    loop  .clr

    ; ---- MARCO EXTERIOR ----
    push  COL_BORDER
    push  [win_h]
    push  [win_w]
    push  0
    push  0
    call  DrawBox

    ; ---- TITULO PRINCIPAL ----
    push  COL_TITLE
    push  sz_title
    push  0
    call  PutStrCenter

    ; ---- FILA URL ----
    push  COL_AMBER
    push  sz_lbl_url
    push  1
    push  2
    call  PutStr

    push  COL_URL
    cmp   [has_url], 1
    je    .show_url
    push  sz_no_url
    jmp   .put_url
.show_url:
    push  sz_url_buf
.put_url:
    push  1
    push  10
    call  PutStr

    ; ---- HINTS DE TECLADO ----
    push  COL_GREEN
    push  sz_hints
    push  2
    push  2
    call  PutStr

    ; ---- SEPARADOR HEADER ----
    push  COL_BORDER
    push  2500h              ; ─
    push  [win_w]
    push  3
    push  0
    call  HLine

    ; ---- COLUMNAS DE NAVEGADORES ----
    xor   ecx, ecx
.col_loop:
    cmp   ecx, [browser_count]
    jge   .footer

    push  ecx
    mov   eax, ecx
    imul  eax, 4
    mov   edi, [col_x + eax]  ; x
    mov   ebx, [col_y + eax]  ; y = 5
    mov   esi, [col_w + eax]  ; ancho

    ; Marco de columna
    mov   edx, COL_NORMAL
    cmp   ecx, [sel_col]
    jne   .col_color
    mov   edx, COL_BORDER_SEL
.col_color:
    push  edx
    push  dword [col_h + eax]
    push  esi
    push  ebx
    push  edi
    call  DrawBox

    ; ---- TITULO DE LA TARJETA (fila 6) ----
    pop   ecx
    push  ecx
    mov   eax, ecx
    imul  eax, SIZEOF_BROWSER

    mov   edx, COL_TITLE
    cmp   ecx, [sel_col]
    jne   .br_name_col
    mov   edx, COL_SELECTED
.br_name_col:
    lea   esi, [browsers + eax + BROWSER_NAME]
    lea   eax, [edi+2]
    push  edx                 ; attr
    push  esi                 ; str
    lea   edx, [ebx+1]        ; y = 6
    push  edx                 ; y
    push  eax                 ; x
    call  PutStr

    ; ---- ETIQUETA [DEFECTO] ----
    pop   ecx
    push  ecx
    mov   eax, ecx
    imul  eax, SIZEOF_BROWSER
    cmp   dword [browsers + eax + BROWSER_IS_DEF], 1
    jne   .no_def_tag

    mov   eax, ecx
    imul  eax, 4
    mov   edx, [col_x + eax]
    add   edx, [col_w + eax]
    sub   edx, 11
    push  COL_GREEN           ; attr
    push  sz_def_label        ; str
    lea   eax, [ebx+1]        ; y = 6
    push  eax                 ; y
    push  edx                 ; x
    call  PutStr

.no_def_tag:
    ; ---- SEPARADOR INTERNO BAJO EL TITULO (fila 7) ----
    mov   eax, ecx
    imul  eax, 4
    lea   edx, [ebx+2]
    push  COL_NORMAL
    push  2500h
    push  dword [col_w + eax]
    push  edx
    push  edi
    call  HLine

    ; ---- LISTA DE PERFILES (fila 8 en adelante) ----
    pop   ecx
    push  ecx
    mov   eax, ecx
    imul  eax, SIZEOF_BROWSER
    mov   edx, dword [browsers + eax + BROWSER_PROF_CNT]
    test  edx, edx
    jz    .no_profs

    ; Renderizar cada perfil
    xor   esi, esi            ; esi = indice de perfil
.prof_render_loop:
    cmp   esi, edx
    jge   .no_profs
    cmp   esi, MAX_PROFILES
    jge   .no_profs

    push  edx
    push  esi

    mov   eax, ecx
    imul  eax, SIZEOF_BROWSER
    mov   edx, esi
    imul  edx, SIZEOF_PROFILE
    lea   edx, [browsers + eax + BROWSER_PROFILES + edx + PROF_DISPNAME]
    mov   [prof_disp_ptr], edx

    ; Determinar color y prefijo de seleccion
    mov   eax, COL_NORMAL
    cmp   ecx, [sel_col]
    jne   .p_normal
    cmp   esi, [sel_row]
    jne   .p_normal
    mov   eax, COL_PROF_SEL

.p_normal:
    lea   edx, [ebx + 3 + esi] ; y = 8 + esi
    lea   ecx, [edi + 2]       ; x = edi + 2
    push  eax                  ; attr
    push  [prof_disp_ptr]      ; str = DisplayName
    push  edx                  ; y
    push  ecx                  ; x
    call  PutStr

    pop   esi
    pop   edx
    inc   esi
    jmp   .prof_render_loop

.no_profs:
    pop   ecx
    inc   ecx
    jmp   .col_loop

.footer:
    ; ---- SEPARADOR FOOTER ----
    mov   eax, [win_h]
    sub   eax, 4
    push  COL_BORDER
    push  2500h
    push  [win_w]
    push  eax
    push  0
    call  HLine

    ; ---- BOTONES DE ACCION ----
    mov   eax, [win_h]
    sub   eax, 3

    ; Boton 1: [Enter] Abrir
    mov   edx, COL_SELECTED
    cmp   [hov_btn], 0
    jne   .b0
    mov   edx, COL_HOVER
.b0:
    push  edx
    push  sz_btn_open
    push  eax
    push  2
    call  PutStr

    ; Boton 2: [C] Copiar URL
    mov   edx, COL_SELECTED
    cmp   [hov_btn], 1
    jne   .b1
    mov   edx, COL_HOVER
.b1:
    push  edx
    push  sz_btn_copy
    push  eax
    push  26
    call  PutStr

    ; Boton 3: [R] Registrar
    mov   edx, COL_SELECTED
    cmp   [hov_btn], 2
    jne   .b2
    mov   edx, COL_HOVER
.b2:
    push  edx
    push  sz_btn_reg
    push  eax
    push  50
    call  PutStr

    ; Boton 4: [Esc] Salir
    mov   edx, COL_SELECTED
    cmp   [hov_btn], 3
    jne   .b3
    mov   edx, COL_HOVER
.b3:
    push  edx
    push  sz_btn_exit
    push  eax
    push  78
    call  PutStr

    ; ---- BARRA DE ESTADO ----
    mov   eax, [win_h]
    sub   eax, 2
    push  COL_GREEN
    push  sz_status
    push  eax
    push  2
    call  PutStr

    ; ---- VOLCAR BUFFER A CONSOLA ----
    mov   [wr_left],   0
    mov   [wr_top],    0
    mov   ax, word [win_w]
    dec   ax
    mov   [wr_right],  ax
    mov   ax, word [win_h]
    dec   ax
    mov   [wr_bottom], ax

    mov   ax, word [win_w]
    mov   [bs_x], ax
    mov   ax, word [win_h]
    mov   [bs_y], ax
    mov   [bc_x], 0
    mov   [bc_y], 0

    push  write_rect
    push  dword [buf_coord]
    push  dword [buf_size]
    push  scr_buf
    push  [h_stdout]
    call  [WriteConsoleOutputW]

    pop   edi
    pop   esi
    pop   ebx
    mov   esp, ebp
    pop   ebp
    ret

; ==============================================================================
; PRIMITIVAS DE DIBUJO
; ==============================================================================

PutCell:
    push  ebp
    mov   ebp, esp
    push  ebx
    mov   eax, [ebp+12]      ; y
    imul  eax, [win_w]
    add   eax, [ebp+8]       ; x
    cmp   eax, MAX_CELLS
    jge   .ret
    cmp   eax, 0
    jl    .ret
    shl   eax, 2
    mov   bx, word [ebp+16]  ; ch
    mov   word [scr_buf + eax], bx
    mov   bx, word [ebp+20]  ; attr
    mov   word [scr_buf + eax + 2], bx
.ret:
    pop   ebx
    pop   ebp
    ret   16

PutStr:
    push  ebp
    mov   ebp, esp
    push  ebx
    push  esi
    push  edi
    mov   edi, [ebp+8]       ; x
    mov   ebx, [ebp+12]      ; y
    mov   esi, [ebp+16]      ; str
    test  esi, esi
    jz    .ret
.loop:
    movzx eax, word [esi]
    test  eax, eax
    jz    .ret
    push  dword [ebp+20]     ; attr
    push  eax                ; ch
    push  ebx                ; y
    push  edi                ; x
    call  PutCell
    inc   edi
    add   esi, 2
    jmp   .loop
.ret:
    pop   edi
    pop   esi
    pop   ebx
    pop   ebp
    ret   16

PutStrCenter:
    push  ebp
    mov   ebp, esp
    push  dword [ebp+12]
    call  StrLenW
    mov   ecx, [win_w]
    sub   ecx, eax
    shr   ecx, 1
    push  dword [ebp+16]     ; attr
    push  dword [ebp+12]     ; str
    push  dword [ebp+8]      ; y
    push  ecx                ; x
    call  PutStr
    pop   ebp
    ret   12

HLine:
    push  ebp
    mov   ebp, esp
    push  ebx
    push  edi
    mov   edi, [ebp+8]       ; x
    mov   ebx, [ebp+12]      ; y
    mov   ecx, [ebp+16]      ; len
.loop:
    test  ecx, ecx
    jz    .ret
    push  dword [ebp+24]     ; attr
    push  dword [ebp+20]     ; ch
    push  ebx
    push  edi
    call  PutCell
    inc   edi
    dec   ecx
    jmp   .loop
.ret:
    pop   edi
    pop   ebx
    pop   ebp
    ret   20

VLine:
    push  ebp
    mov   ebp, esp
    push  ebx
    push  esi
    push  edi
    mov   edi, [ebp+8]       ; x
    mov   esi, [ebp+12]      ; y
    mov   ecx, [ebp+16]      ; len
.loop:
    test  ecx, ecx
    jz    .ret
    push  dword [ebp+24]     ; attr
    push  dword [ebp+20]     ; ch
    push  esi
    push  edi
    call  PutCell
    inc   esi
    dec   ecx
    jmp   .loop
.ret:
    pop   edi
    pop   esi
    pop   ebx
    pop   ebp
    ret   20

DrawBox:
    push  ebp
    mov   ebp, esp
    sub   esp, 16
    push  ebx
    push  esi
    push  edi
    mov   edi, [ebp+8]       ; x
    mov   esi, [ebp+12]      ; y
    mov   ebx, [ebp+16]      ; w
    mov   edx, [ebp+20]      ; h
    mov   eax, [ebp+24]      ; attr

    mov   ecx, edi
    add   ecx, ebx
    dec   ecx
    mov   [ebp-4], ecx       ; right_x

    mov   ecx, esi
    add   ecx, edx
    dec   ecx
    mov   [ebp-8], ecx       ; bottom_y

    ; ┌ ┐ └ ┘
    push  eax
    push  250Ch
    push  esi
    push  edi
    call  PutCell

    push  eax
    push  2510h
    push  esi
    push  dword [ebp-4]
    call  PutCell

    push  eax
    push  2514h
    push  dword [ebp-8]
    push  edi
    call  PutCell

    push  eax
    push  2518h
    push  dword [ebp-8]
    push  dword [ebp-4]
    call  PutCell

    ; ─ Superior e Inferior
    mov   ecx, ebx
    sub   ecx, 2
    lea   edx, [edi+1]
    push  eax
    push  2500h
    push  ecx
    push  esi
    push  edx
    call  HLine

    push  eax
    push  2500h
    push  ecx
    push  dword [ebp-8]
    push  edx
    call  HLine

    ; │ Izquierda y Derecha
    mov   ecx, [ebp+20]
    sub   ecx, 2
    lea   edx, [esi+1]
    push  eax
    push  2502h
    push  ecx
    push  edx
    push  edi
    call  VLine

    push  eax
    push  2502h
    push  ecx
    push  edx
    push  dword [ebp-4]
    call  VLine

    pop   edi
    pop   esi
    pop   ebx
    mov   esp, ebp
    pop   ebp
    ret   20

; ==============================================================================
; DETECCION DE NAVEGADORES
; ==============================================================================
DetectBrowsers:
    mov   [browser_count], 0

    push  260
    push  env_localapp
    push  sz_LOCALAPPDATA
    call  [GetEnvironmentVariableW]
    mov   word [env_localapp + eax*2], 0

    push  260
    push  env_appdata
    push  sz_APPDATA
    call  [GetEnvironmentVariableW]
    mov   word [env_appdata + eax*2], 0

    push  260
    push  env_pw6432
    push  sz_PROGRAMW6432
    call  [GetEnvironmentVariableW]
    test  eax, eax
    jnz   .got_pw6432
    push  260
    push  env_pw6432
    push  sz_PROGRAMFILES
    call  [GetEnvironmentVariableW]
.got_pw6432:
    mov   word [env_pw6432 + eax*2], 0

    push  260
    push  env_pfiles86
    push  sz_PROGRAMFILES86
    call  [GetEnvironmentVariableW]
    mov   word [env_pfiles86 + eax*2], 0

    ; --------------------------------------------------------------------------
    ; 1. GOOGLE CHROME
    ; --------------------------------------------------------------------------
    cmp   word [env_pw6432], 0
    je    .chk_chrome_local
    push  sz_chrome_sub
    push  env_pw6432
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    jne   .add_chrome_found

.chk_chrome_local:
    cmp   word [env_localapp], 0
    je    .chk_chrome_86
    push  sz_chrome_sub
    push  env_localapp
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    jne   .add_chrome_found

.chk_chrome_86:
    cmp   word [env_pfiles86], 0
    je    .chk_edge
    push  sz_chrome_sub
    push  env_pfiles86
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    je    .chk_edge

.add_chrome_found:
    call  .add_chrome
    inc   [browser_count]

.chk_edge:
    ; --------------------------------------------------------------------------
    ; 2. MICROSOFT EDGE
    ; --------------------------------------------------------------------------
    cmp   word [env_pfiles86], 0
    je    .edge_pw6432
    push  sz_edge_sub
    push  env_pfiles86
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    jne   .add_edge_found

.edge_pw6432:
    cmp   word [env_pw6432], 0
    je    .chk_opera
    push  sz_edge_sub
    push  env_pw6432
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    je    .chk_opera

.add_edge_found:
    call  .add_edge_fn
    inc   [browser_count]

.chk_opera:
    ; --------------------------------------------------------------------------
    ; 3. OPERA STABLE
    ; --------------------------------------------------------------------------
    push  sz_opera_path
    call  [GetFileAttributesW]
    cmp   eax, -1
    jne   .add_opera_found

    cmp   word [env_localapp], 0
    je    .chk_opera_pf
    push  sz_opera_sub
    push  env_localapp
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    jne   .add_opera_found_buf

.chk_opera_pf:
    cmp   word [env_pw6432], 0
    je    .chk_opera_air
    push  sz_opera_sub2
    push  env_pw6432
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    je    .chk_opera_air

.add_opera_found_buf:
    call  .add_opera_buf
    inc   [browser_count]
    jmp   .chk_opera_air

.add_opera_found:
    call  .add_opera
    inc   [browser_count]

.chk_opera_air:
    ; --------------------------------------------------------------------------
    ; 4. OPERA AIR
    ; --------------------------------------------------------------------------
    cmp   word [env_pw6432], 0
    je    .chk_opera_air_local
    push  sz_opera_air_sub
    push  env_pw6432
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    jne   .add_opera_air_found

.chk_opera_air_local:
    cmp   word [env_localapp], 0
    je    .chk_brave
    push  sz_opera_air_local_sub
    push  env_localapp
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    je    .chk_brave

.add_opera_air_found:
    call  .add_opera_air
    inc   [browser_count]

.chk_brave:
    ; --------------------------------------------------------------------------
    ; 5. BRAVE BROWSER
    ; --------------------------------------------------------------------------
    cmp   word [env_pw6432], 0
    je    .chk_brave_local
    push  sz_brave_sub
    push  env_pw6432
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    jne   .add_brave_found

.chk_brave_local:
    cmp   word [env_localapp], 0
    je    .chk_firefox
    push  sz_brave_sub
    push  env_localapp
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    je    .chk_firefox

.add_brave_found:
    call  .add_brave
    inc   [browser_count]

.chk_firefox:
    ; --------------------------------------------------------------------------
    ; 6. MOZILLA FIREFOX
    ; --------------------------------------------------------------------------
    cmp   word [env_pw6432], 0
    je    .detect_done
    push  sz_firefox_sub
    push  env_pw6432
    push  path_buf
    call  FmtPath2
    push  path_buf
    call  [GetFileAttributesW]
    cmp   eax, -1
    je    .detect_done
    call  .add_firefox
    inc   [browser_count]

.detect_done:
    ret

.add_chrome:
    mov   eax, [browser_count]
    imul  eax, SIZEOF_BROWSER
    lea   edi, [browsers + eax]
    push  sz_br_chrome
    push  edi
    call  StrCpyW
    push  path_buf
    lea   edx, [edi+BROWSER_PATH]
    push  edx
    call  StrCpyW
    mov   dword [edi+BROWSER_IS_DEF], 1

    ; Cargar perfiles reales de Chrome
    push  sz_chrome_state_sub
    push  env_localapp
    push  state_path_buf
    call  FmtPath2
    push  edi
    push  state_path_buf
    call  ParseChromiumProfiles
    ret

.add_edge_fn:
    mov   eax, [browser_count]
    imul  eax, SIZEOF_BROWSER
    lea   edi, [browsers + eax]
    push  sz_br_edge
    push  edi
    call  StrCpyW
    push  path_buf
    lea   edx, [edi+BROWSER_PATH]
    push  edx
    call  StrCpyW
    mov   dword [edi+BROWSER_IS_DEF], 0

    ; Cargar perfiles de Edge
    push  sz_edge_state_sub
    push  env_localapp
    push  state_path_buf
    call  FmtPath2
    push  edi
    push  state_path_buf
    call  ParseChromiumProfiles
    ret

.add_opera:
    mov   eax, [browser_count]
    imul  eax, SIZEOF_BROWSER
    lea   edi, [browsers + eax]
    push  sz_br_opera
    push  edi
    call  StrCpyW
    push  sz_opera_path
    lea   edx, [edi+BROWSER_PATH]
    push  edx
    call  StrCpyW
    mov   dword [edi+BROWSER_IS_DEF], 0

    ; Cargar perfiles de Opera
    push  sz_opera_state_sub
    push  env_appdata
    push  state_path_buf
    call  FmtPath2
    push  edi
    push  state_path_buf
    call  ParseChromiumProfiles
    ret

.add_opera_buf:
    mov   eax, [browser_count]
    imul  eax, SIZEOF_BROWSER
    lea   edi, [browsers + eax]
    push  sz_br_opera
    push  edi
    call  StrCpyW
    push  path_buf
    lea   edx, [edi+BROWSER_PATH]
    push  edx
    call  StrCpyW
    mov   dword [edi+BROWSER_IS_DEF], 0

    push  sz_opera_state_sub
    push  env_appdata
    push  state_path_buf
    call  FmtPath2
    push  edi
    push  state_path_buf
    call  ParseChromiumProfiles
    ret

.add_opera_air:
    mov   eax, [browser_count]
    imul  eax, SIZEOF_BROWSER
    lea   edi, [browsers + eax]
    push  sz_br_opera_air
    push  edi
    call  StrCpyW
    push  path_buf
    lea   edx, [edi+BROWSER_PATH]
    push  edx
    call  StrCpyW
    mov   dword [edi+BROWSER_IS_DEF], 0

    push  sz_opera_air_state_sub
    push  env_appdata
    push  state_path_buf
    call  FmtPath2
    push  edi
    push  state_path_buf
    call  ParseChromiumProfiles
    ret

.add_brave:
    mov   eax, [browser_count]
    imul  eax, SIZEOF_BROWSER
    lea   edi, [browsers + eax]
    push  sz_br_brave
    push  edi
    call  StrCpyW
    push  path_buf
    lea   edx, [edi+BROWSER_PATH]
    push  edx
    call  StrCpyW
    mov   dword [edi+BROWSER_IS_DEF], 0

    push  sz_brave_state_sub
    push  env_localapp
    push  state_path_buf
    call  FmtPath2
    push  edi
    push  state_path_buf
    call  ParseChromiumProfiles
    ret

.add_firefox:
    mov   eax, [browser_count]
    imul  eax, SIZEOF_BROWSER
    lea   edi, [browsers + eax]
    push  sz_br_firefox
    push  edi
    call  StrCpyW
    push  path_buf
    lea   edx, [edi+BROWSER_PATH]
    push  edx
    call  StrCpyW
    mov   dword [edi+BROWSER_IS_DEF], 0
    mov   dword [edi+BROWSER_PROF_CNT], 1
    push  sz_prof_default
    lea   edx, [edi + BROWSER_PROFILES + PROF_DISPNAME]
    push  edx
    call  StrCpyW
    ret

AddFallbackBrowser:
    lea   edi, [browsers]
    push  sz_br_edge
    push  edi
    call  StrCpyW
    push  sz_edge_fallback
    lea   edx, [edi+BROWSER_PATH]
    push  edx
    call  StrCpyW
    mov   dword [edi+BROWSER_IS_DEF], 1
    mov   dword [edi+BROWSER_PROF_CNT], 1
    push  sz_prof_default
    lea   edx, [edi + BROWSER_PROFILES + PROF_DISPNAME]
    push  edx
    call  StrCpyW
    mov   [browser_count], 1
    ret

; ==============================================================================
; PARSER ROBUSTO DE PERFILES CHROMIUM (Brace Nesting Depth Parser)
; ==============================================================================
ParseChromiumProfiles:
    push  ebp
    mov   ebp, esp
    sub   esp, 16            ; ebp-4 = brace_depth, ebp-8 = current_prof_ptr
    push  ebx
    push  esi
    push  edi

    mov   esi, [ebp+8]       ; sz_state_file
    mov   edi, [ebp+12]      ; p_browser

    mov   dword [edi+BROWSER_PROF_CNT], 0
    mov   dword [ebp-4], 0
    mov   dword [ebp-8], 0

    ; Abrir archivo Local State
    push  0
    push  80h                ; FILE_ATTRIBUTE_NORMAL
    push  3                  ; OPEN_EXISTING
    push  0
    push  1                  ; FILE_SHARE_READ
    push  80000000h          ; GENERIC_READ
    push  esi
    call  [CreateFileW]
    cmp   eax, -1
    je    .fallback_def
    mov   [h_file], eax

    ; Leer hasta JSON_BUF_SIZE
    push  0
    push  bytes_read
    push  JSON_BUF_SIZE - 2
    push  json_buf
    push  [h_file]
    call  [ReadFile]

    push  [h_file]
    call  [CloseHandle]

    mov   eax, [bytes_read]
    test  eax, eax
    jz    .fallback_def
    mov   byte [json_buf + eax], 0

    ; Buscar '"info_cache"'
    mov   esi, json_buf
    mov   ecx, [bytes_read]
    sub   ecx, 15
    jle   .fallback_def

.find_ic:
    cmp   byte [esi], '"'
    jne   .next_ic_char
    cmp   byte [esi+1], 'i'
    jne   .next_ic_char
    cmp   byte [esi+2], 'n'
    jne   .next_ic_char
    cmp   byte [esi+3], 'f'
    jne   .next_ic_char
    cmp   byte [esi+4], 'o'
    jne   .next_ic_char
    cmp   byte [esi+5], '_'
    jne   .next_ic_char
    cmp   byte [esi+6], 'c'
    jne   .next_ic_char
    cmp   byte [esi+7], 'a'
    jne   .next_ic_char
    cmp   byte [esi+8], 'c'
    jne   .next_ic_char
    cmp   byte [esi+9], 'h'
    jne   .next_ic_char
    cmp   byte [esi+10], 'e'
    jne   .next_ic_char
    cmp   byte [esi+11], '"'
    jne   .next_ic_char
    add   esi, 12
    jmp   .found_ic

.next_ic_char:
    inc   esi
    dec   ecx
    jnz   .find_ic
    jmp   .fallback_def

.found_ic:
.seek_ic_open:
    cmp   byte [esi], 0
    je    .finish
    cmp   byte [esi], '{'
    je    .start_ic
    inc   esi
    jmp   .seek_ic_open

.start_ic:
    inc   esi
    mov   dword [ebp-4], 1   ; brace_depth = 1

.json_scan_loop:
    cmp   byte [esi], 0
    je    .finish
    movzx eax, byte [esi]

    cmp   al, '"'
    je    .handle_quoted_string

    cmp   al, '{'
    jne   .chk_close_brace
    inc   dword [ebp-4]
    inc   esi
    jmp   .json_scan_loop

.chk_close_brace:
    cmp   al, '}'
    jne   .next_json_char
    dec   dword [ebp-4]
    cmp   dword [ebp-4], 0
    jle   .finish
    inc   esi
    jmp   .json_scan_loop

.next_json_char:
    inc   esi
    jmp   .json_scan_loop

.handle_quoted_string:
    mov   edx, [ebp-4]
    cmp   edx, 1
    je    .handle_depth1_key
    cmp   edx, 2
    je    .handle_depth2_key
    jmp   .skip_any_string

.handle_depth1_key:
    mov   edx, [edi+BROWSER_PROF_CNT]
    cmp   edx, MAX_PROFILES
    jge   .skip_any_string

    inc   esi
    mov   eax, [edi+BROWSER_PROF_CNT]
    imul  eax, SIZEOF_PROFILE
    lea   ebx, [edi + BROWSER_PROFILES + eax]
    mov   [ebp-8], ebx

    xor   ecx, ecx
.copy_dirname:
    movzx edx, byte [esi]
    cmp   dl, '"'
    je    .dirname_end
    cmp   dl, 0
    je    .finish
    cmp   dl, '\'
    jne   .save_dir_ch
    inc   esi
    movzx edx, byte [esi]
.save_dir_ch:
    cmp   ecx, 28
    jge   .dirname_skip
    mov   word [ebx + PROF_DIRNAME + ecx*2], dx
    mov   word [ebx + PROF_DISPNAME + ecx*2], dx
    inc   ecx
.dirname_skip:
    inc   esi
    jmp   .copy_dirname
.dirname_end:
    mov   word [ebx + PROF_DIRNAME + ecx*2], 0
    mov   word [ebx + PROF_DISPNAME + ecx*2], 0
    inc   dword [edi+BROWSER_PROF_CNT]
    inc   esi
    jmp   .json_scan_loop

.handle_depth2_key:
    cmp   byte [esi+1], 'n'
    jne   .skip_any_string
    cmp   byte [esi+2], 'a'
    jne   .skip_any_string
    cmp   byte [esi+3], 'm'
    jne   .skip_any_string
    cmp   byte [esi+4], 'e'
    jne   .skip_any_string
    cmp   byte [esi+5], '"'
    jne   .skip_any_string

    add   esi, 6
.seek_name_colon:
    cmp   byte [esi], 0
    je    .finish
    cmp   byte [esi], ':'
    je    .found_name_colon
    inc   esi
    jmp   .seek_name_colon
.found_name_colon:
    inc   esi
.seek_name_val_q:
    cmp   byte [esi], 0
    je    .finish
    cmp   byte [esi], '"'
    je    .read_name_val
    inc   esi
    jmp   .seek_name_val_q
.read_name_val:
    inc   esi
    mov   ebx, [ebp-8]
    test  ebx, ebx
    jz    .skip_any_string

    xor   ecx, ecx
.copy_dispname:
    movzx edx, byte [esi]
    cmp   dl, '"'
    je    .dispname_end
    cmp   dl, 0
    je    .finish
    cmp   dl, '\'
    jne   .save_disp_char
    inc   esi
    movzx edx, byte [esi]
.save_disp_char:
    cmp   ecx, 28
    jge   .dispname_skip
    mov   word [ebx + PROF_DISPNAME + ecx*2], dx
    inc   ecx
.dispname_skip:
    inc   esi
    jmp   .copy_dispname
.dispname_end:
    mov   word [ebx + PROF_DISPNAME + ecx*2], 0
    inc   esi
    jmp   .json_scan_loop

.skip_any_string:
    inc   esi
.skip_str_inner:
    cmp   byte [esi], 0
    je    .finish
    cmp   byte [esi], '\'
    jne   .chk_str_end_sq
    add   esi, 2
    jmp   .skip_str_inner
.chk_str_end_sq:
    cmp   byte [esi], '"'
    je    .str_skipped_sq
    inc   esi
    jmp   .skip_str_inner
.str_skipped_sq:
    inc   esi
    jmp   .json_scan_loop

.finish:
    cmp   dword [edi+BROWSER_PROF_CNT], 0
    jne   .done

.fallback_def:
    mov   dword [edi+BROWSER_PROF_CNT], 1
    push  sz_prof_default
    lea   edx, [edi + BROWSER_PROFILES + PROF_DISPNAME]
    push  edx
    call  StrCpyW

.done:
    pop   edi
    pop   esi
    pop   ebx
    mov   esp, ebp
    pop   ebp
    ret   8

; ==============================================================================
; LANZAMIENTO
; ==============================================================================
LaunchBrowser:
    mov   eax, [sel_col]
    imul  eax, SIZEOF_BROWSER
    lea   esi, [browsers + eax + BROWSER_PATH]

    push  cmd_buf
    call  ZeroW

    mov   edi, cmd_buf
    mov   word [edi], '"'
    add   edi, 2

    push  esi
    push  edi
    call  StrCatW

    push  cmd_buf
    call  StrLenW
    shl   eax, 1
    lea   edi, [cmd_buf + eax]
    mov   word [edi], '"'
    add   edi, 2
    mov   word [edi], 0

    ; Agregar --profile-directory="<DirName>" si existe perfil
    mov   eax, [sel_col]
    imul  eax, SIZEOF_BROWSER
    mov   ebx, [sel_row]
    imul  ebx, SIZEOF_PROFILE
    lea   edx, [browsers + eax + BROWSER_PROFILES + ebx + PROF_DIRNAME]
    cmp   word [edx], 0
    je    .append_url

    push  sz_prof_arg_prefix
    push  cmd_buf
    call  StrCatW

    push  edx
    push  cmd_buf
    call  StrCatW

    push  cmd_buf
    call  StrLenW
    shl   eax, 1
    lea   edi, [cmd_buf + eax]
    mov   word [edi], '"'
    add   edi, 2
    mov   word [edi], 0

.append_url:
    cmp   [has_url], 1
    jne   .exec

    push  cmd_buf
    call  StrLenW
    shl   eax, 1
    lea   edi, [cmd_buf + eax]
    mov   word [edi], ' '
    add   edi, 2
    mov   word [edi], '"'
    add   edi, 2
    mov   word [edi], 0

    push  sz_url_buf
    push  cmd_buf
    call  StrCatW

    push  cmd_buf
    call  StrLenW
    shl   eax, 1
    lea   edi, [cmd_buf + eax]
    mov   word [edi], '"'
    add   edi, 2
    mov   word [edi], 0

.exec:
    mov   [si_cb], 68
    push  proc_info
    push  startup_info
    push  0
    push  0
    push  0
    push  0
    push  0
    push  0
    push  cmd_buf
    push  0
    call  [CreateProcessW]
    test  eax, eax
    jz    .ret
    push  [pi_proc]
    call  [CloseHandle]
    push  [pi_thrd]
    call  [CloseHandle]
.ret:
    ret

CopyUrl:
    cmp   [has_url], 1
    jne   .ret
    push  0
    call  [OpenClipboard]
    test  eax, eax
    jz    .ret
    call  [EmptyClipboard]

    push  sz_url_buf
    call  StrLenW
    inc   eax
    shl   eax, 1
    push  eax
    push  2
    call  [GlobalAlloc]
    test  eax, eax
    jz    .close
    mov   esi, eax

    push  esi
    call  [GlobalLock]
    test  eax, eax
    jz    .close
    push  sz_url_buf
    push  eax
    call  StrCpyW
    push  esi
    call  [GlobalUnlock]
    push  esi
    push  13
    call  [SetClipboardData]

.close:
    call  [CloseClipboard]
.ret:
    ret

RegisterBrowser:
    push  1
    push  0
    push  0
    push  sz_settings_uri
    push  sz_open_verb
    push  0
    call  [ShellExecuteW]
    ret

; ==============================================================================
; STRINGS
; ==============================================================================
StrLenW:
    push  ebp
    mov   ebp, esp
    push  esi
    mov   esi, [ebp+8]
    xor   eax, eax
    test  esi, esi
    jz    .ret
.loop:
    cmp   word [esi], 0
    je    .ret
    inc   eax
    add   esi, 2
    jmp   .loop
.ret:
    pop   esi
    pop   ebp
    ret   4

StrCpyW:
    push  ebp
    mov   ebp, esp
    push  esi
    push  edi
    mov   edi, [ebp+8]
    mov   esi, [ebp+12]
    test  edi, edi
    jz    .ret
    test  esi, esi
    jz    .zero
.loop:
    mov   ax, word [esi]
    mov   word [edi], ax
    test  ax, ax
    jz    .ret
    add   esi, 2
    add   edi, 2
    jmp   .loop
.zero:
    mov   word [edi], 0
.ret:
    pop   edi
    pop   esi
    pop   ebp
    ret   8

StrCatW:
    push  ebp
    mov   ebp, esp
    push  esi
    push  edi
    mov   edi, [ebp+8]
    mov   esi, [ebp+12]
    test  edi, edi
    jz    .ret
    test  esi, esi
    jz    .ret
.find_end:
    cmp   word [edi], 0
    je    .copy
    add   edi, 2
    jmp   .find_end
.copy:
    mov   ax, word [esi]
    mov   word [edi], ax
    test  ax, ax
    jz    .ret
    add   esi, 2
    add   edi, 2
    jmp   .copy
.ret:
    pop   edi
    pop   esi
    pop   ebp
    ret   8

StrCmpIW:
    push  ebp
    mov   ebp, esp
    push  esi
    push  edi
    mov   esi, [ebp+8]
    mov   edi, [ebp+12]
    test  esi, esi
    jz    .diff
    test  edi, edi
    jz    .diff
.loop:
    movzx eax, word [esi]
    movzx edx, word [edi]
    cmp   eax, 'A'
    jl    .nla
    cmp   eax, 'Z'
    jg    .nla
    add   eax, 32
.nla:
    cmp   edx, 'A'
    jl    .nld
    cmp   edx, 'Z'
    jg    .nld
    add   edx, 32
.nld:
    cmp   eax, edx
    jne   .diff
    test  eax, eax
    jz    .equal
    add   esi, 2
    add   edi, 2
    jmp   .loop
.equal:
    xor   eax, eax
    pop   edi
    pop   esi
    pop   ebp
    ret   8
.diff:
    mov   eax, 1
    pop   edi
    pop   esi
    pop   ebp
    ret   8

FmtPath2:
    push  ebp
    mov   ebp, esp
    push  esi
    push  edi
    mov   edi, [ebp+8]
    mov   word [edi], 0
    mov   esi, [ebp+12]
    push  esi
    push  edi
    call  StrCpyW
    mov   esi, [ebp+16]
    push  esi
    push  edi
    call  StrCatW
    pop   edi
    pop   esi
    pop   ebp
    ret   12

ZeroW:
    push  ebp
    mov   ebp, esp
    push  edi
    mov   edi, [ebp+8]
    mov   ecx, 512
    xor   eax, eax
    rep   stosd
    pop   edi
    pop   ebp
    ret   4

; ==============================================================================
; DATA
; ==============================================================================
section '.data' data readable writeable

argc          dd 0
p_argv        dd 0
p_cmdline     dd 0
has_url       dd 0
browser_count dd 0
sel_col       dd 0
sel_row       dd 0
hov_btn       dd -1

win_w         dd 100
win_h         dd 28

h_stdout      dd 0
h_stdin       dd 0
orig_in_mode  dd 0
orig_out_mode dd 0
events_read   dd 0
h_file        dd 0
bytes_read    dd 0
prof_disp_ptr dd 0

layout_rem    dd 0
layout_h      dd 0

col_x         rd MAX_BROWSERS
col_y         rd MAX_BROWSERS
col_w         rd MAX_BROWSERS
col_h         rd MAX_BROWSERS

; Cadenas UTF-16
sz_app_title    du 'NEUTRO Switcher Browser',0
sz_tui_title    du 'NEUTRO Switcher Browser v2.0 (ASM Puro Win32)',0
sz_title        du ' === NEUTRO SWITCHER BROWSER v2.0 === ',0
sz_lbl_url      du ' URL: ',0
sz_no_url       du '[ Modo Selector Interactivo — Sin URL ]',0
sz_hints        du ' [1-4] Lanzar directo  |  [<- -> / Tab] Moverse  |  [^ v] Elegir Perfil  |  [Enter / Clic] Abrir',0
sz_def_label    du '[DEFECTO]',0

sz_btn_open     du ' [Enter] Abrir ',0
sz_btn_copy     du ' [C] Copiar URL ',0
sz_btn_reg      du ' [R] Auto-Registrar Default ',0
sz_btn_exit     du ' [Esc] Salir ',0

sz_st_copied    du 'URL copiada exitosamente al portapapeles de Windows.',0
sz_st_registered du 'Registrado en el sistema. Abre Configuracion para confirmar como predeterminado.',0
sz_status       du 'Listo. Presiona 1-4 para lanzar directo, o Flechas para elegir perfil y Enter.',0

sz_br_chrome    du ' Google Chrome ',0
sz_br_edge      du ' Microsoft Edge ',0
sz_br_opera     du ' Opera Stable ',0
sz_br_opera_air du ' Opera Air ',0
sz_br_brave     du ' Brave Browser ',0
sz_br_firefox   du ' Mozilla Firefox ',0
sz_prof_default du 'Perfil Principal',0

sz_prof_arg_prefix du ' --profile-directory="',0

sz_chrome_sub          du '\Google\Chrome\Application\chrome.exe',0
sz_edge_sub            du '\Microsoft\Edge\Application\msedge.exe',0
sz_opera_sub           du '\Programs\Opera\launcher.exe',0
sz_opera_sub2          du '\Opera\launcher.exe',0
sz_opera_air_sub       du '\Opera Air\opera.exe',0
sz_opera_air_local_sub du '\Programs\Opera Air\launcher.exe',0
sz_brave_sub           du '\BraveSoftware\Brave-Browser\Application\brave.exe',0
sz_firefox_sub         du '\Mozilla Firefox\firefox.exe',0
sz_opera_path          du 'D:\OPERA\opera.exe',0
sz_edge_fallback       du 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',0

sz_chrome_state_sub    du '\Google\Chrome\User Data\Local State',0
sz_edge_state_sub      du '\Microsoft\Edge\User Data\Local State',0
sz_opera_state_sub     du '\Opera Software\Opera Stable\Local State',0
sz_opera_air_state_sub du '\Opera Software\Opera Air\Local State',0
sz_brave_state_sub     du '\BraveSoftware\Brave-Browser\User Data\Local State',0

sz_LOCALAPPDATA   du 'LOCALAPPDATA',0
sz_APPDATA        du 'APPDATA',0
sz_PROGRAMW6432   du 'ProgramW6432',0
sz_PROGRAMFILES   du 'ProgramFiles',0
sz_PROGRAMFILES86 du 'ProgramFiles(x86)',0

sz_arg_register du '--register',0
sz_arg_help     du '--help',0
sz_open_verb    du 'open',0
sz_settings_uri du 'ms-settings:defaultapps',0

sz_msg_registered du 'NEUTRO Switcher registrado como navegador predeterminado.',0
sz_msg_help       du 'NEUTRO Switcher Browser v2.0 (ASM Puro x86)',13,10,'Uso: neutro-switcher.exe [URL | --register | --help]',0

sz_url_buf      rw 1024
cmd_buf         rw 2048
path_buf        rw 260
state_path_buf  rw 260
env_localapp    rw 260
env_appdata     rw 260
env_pw6432      rw 260
env_pfiles86    rw 260

browsers        rb MAX_BROWSERS * SIZEOF_BROWSER

align 4
cursor_info:
  ci_size dd 1
  ci_vis  dd 0

align 4
csbi:
  csbi_bsx    dw 0
  csbi_bsy    dw 0
  csbi_cx     dw 0
  csbi_cy     dw 0
  csbi_attr   dw 0
  csbi_wl     dw 0
  csbi_wt     dw 0
  csbi_wr     dw 0
  csbi_wb     dw 0
  csbi_maxx   dw 0
  csbi_maxy   dw 0

align 4
write_rect:
  wr_left   dw 0
  wr_top    dw 0
  wr_right  dw 0
  wr_bottom dw 0

align 4
buf_size:
  bs_x dw 0
  bs_y dw 0

align 4
buf_coord:
  bc_x dw 0
  bc_y dw 0

align 4
startup_info:
  si_cb         dd 68
  si_reserved   dd 0
  si_desktop    dd 0
  si_title      dd 0
  si_x          dd 0
  si_y          dd 0
  si_xs         dd 0
  si_ys         dd 0
  si_xcc        dd 0
  si_ycc        dd 0
  si_fill       dd 0
  si_flags      dd 0
  si_show       dw 0
  si_reserved2  dw 0
  si_res2       dd 0
  si_stdin      dd 0
  si_stdout     dd 0
  si_stderr     dd 0

align 4
proc_info:
  pi_proc   dd 0
  pi_thrd   dd 0
  pi_pid    dd 0
  pi_tid    dd 0

input_buf  rb 32 * 20

align 4
scr_buf    rb MAX_CELLS * 4

align 4
json_buf   rb JSON_BUF_SIZE

; ==============================================================================
; IMPORT DIRECTORY
; ==============================================================================
section '.idata' import data readable writeable

  dd 0,0,0, rva k32_name, rva k32_tbl
  dd 0,0,0, rva u32_name, rva u32_tbl
  dd 0,0,0, rva sh32_name, rva sh32_tbl
  dd 0,0,0,0,0

  k32_tbl:
    GetStdHandle            dd rva _GetStdHandle
    GetConsoleMode          dd rva _GetConsoleMode
    SetConsoleMode          dd rva _SetConsoleMode
    GetConsoleScreenBufferInfo dd rva _GetCSBI
    ReadConsoleInputW       dd rva _ReadConsoleInputW
    WriteConsoleOutputW     dd rva _WriteConsoleOutputW
    SetConsoleCursorInfo    dd rva _SetConsoleCursorInfo
    SetConsoleTitleW        dd rva _SetConsoleTitleW
    GetCommandLineW         dd rva _GetCommandLineW
    CreateProcessW          dd rva _CreateProcessW
    CloseHandle             dd rva _CloseHandle
    ExitProcess             dd rva _ExitProcess
    GetEnvironmentVariableW dd rva _GetEnvVar
    GetFileAttributesW      dd rva _GetFileAttrib
    CreateFileW             dd rva _CreateFileW
    ReadFile                dd rva _ReadFile
    GlobalAlloc             dd rva _GlobalAlloc
    GlobalLock              dd rva _GlobalLock
    GlobalUnlock            dd rva _GlobalUnlock
    AllocConsole            dd rva _AllocConsole
    Sleep                   dd rva _Sleep
    dd 0

  u32_tbl:
    OpenClipboard   dd rva _OpenClipboard
    EmptyClipboard  dd rva _EmptyClipboard
    SetClipboardData dd rva _SetClipboardData
    CloseClipboard  dd rva _CloseClipboard
    MessageBoxW     dd rva _MessageBoxW
    dd 0

  sh32_tbl:
    CommandLineToArgvW dd rva _CmdLineToArgvW
    ShellExecuteW      dd rva _ShellExecuteW
    dd 0

  k32_name   db 'KERNEL32.DLL',0
  u32_name   db 'USER32.DLL',0
  sh32_name  db 'SHELL32.DLL',0

  _GetStdHandle            dw 0
    db 'GetStdHandle',0
  _GetConsoleMode          dw 0
    db 'GetConsoleMode',0
  _SetConsoleMode          dw 0
    db 'SetConsoleMode',0
  _GetCSBI                 dw 0
    db 'GetConsoleScreenBufferInfo',0
  _ReadConsoleInputW       dw 0
    db 'ReadConsoleInputW',0
  _WriteConsoleOutputW     dw 0
    db 'WriteConsoleOutputW',0
  _SetConsoleCursorInfo    dw 0
    db 'SetConsoleCursorInfo',0
  _SetConsoleTitleW        dw 0
    db 'SetConsoleTitleW',0
  _GetCommandLineW         dw 0
    db 'GetCommandLineW',0
  _CreateProcessW          dw 0
    db 'CreateProcessW',0
  _CloseHandle             dw 0
    db 'CloseHandle',0
  _ExitProcess             dw 0
    db 'ExitProcess',0
  _GetEnvVar               dw 0
    db 'GetEnvironmentVariableW',0
  _GetFileAttrib           dw 0
    db 'GetFileAttributesW',0
  _CreateFileW             dw 0
    db 'CreateFileW',0
  _ReadFile                dw 0
    db 'ReadFile',0
  _GlobalAlloc             dw 0
    db 'GlobalAlloc',0
  _GlobalLock              dw 0
    db 'GlobalLock',0
  _GlobalUnlock            dw 0
    db 'GlobalUnlock',0
  _AllocConsole            dw 0
    db 'AllocConsole',0
  _Sleep                   dw 0
    db 'Sleep',0

  _OpenClipboard   dw 0
    db 'OpenClipboard',0
  _EmptyClipboard  dw 0
    db 'EmptyClipboard',0
  _SetClipboardData dw 0
    db 'SetClipboardData',0
  _CloseClipboard  dw 0
    db 'CloseClipboard',0
  _MessageBoxW     dw 0
    db 'MessageBoxW',0

  _CmdLineToArgvW  dw 0
    db 'CommandLineToArgvW',0
  _ShellExecuteW   dw 0
    db 'ShellExecuteW',0
