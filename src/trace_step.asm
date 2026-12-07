format PE console 4.0
entry start

section '.text' code readable executable

start:
    ; Step 1: Cmd line
    call    [GetCommandLineW]
    push    sz_t
    push    sz_m1
    push    0
    call    [MessageBoxW]

    ; Step 2: DetectBrowsers
    call    DetectBrowsers
    push    sz_t
    push    sz_m2
    push    0
    call    [MessageBoxW]

    ; Step 3: InitConsole
    call    InitConsole
    push    sz_t
    push    sz_m3
    push    0
    call    [MessageBoxW]

    ; Step 4: RenderTui
    call    UpdateDimensions
    call    CalculateLayout
    call    RenderTui
    push    sz_t
    push    sz_m4
    push    0
    call    [MessageBoxW]

    push    0
    call    [ExitProcess]

DetectBrowsers:
    ret

InitConsole:
    push    -11
    call    [GetStdHandle]
    mov     [h_stdout], eax
    push    -10
    call    [GetStdHandle]
    mov     [h_stdin], eax
    ret

UpdateDimensions:
    mov     [win_w], 90
    mov     [win_h], 25
    ret

CalculateLayout:
    ret

RenderTui:
    ret

section '.data' data readable writeable
sz_t  du 'DEBUG',0
sz_m1 du '1. CmdLine OK',0
sz_m2 du '2. Detect OK',0
sz_m3 du '3. Console OK',0
sz_m4 du '4. Render OK',0
h_stdout dd 0
h_stdin  dd 0
win_w    dd 90
win_h    dd 25

section '.idata' import data readable writeable
  dd 0,0,0,rva kernel_name,rva kernel_table
  dd 0,0,0,rva user_name,rva user_table
  dd 0,0,0,0,0

  kernel_table:
    GetStdHandle    dd rva _GetStdHandle
    GetCommandLineW dd rva _GetCommandLineW
    ExitProcess     dd rva _ExitProcess
    dd 0

  user_table:
    MessageBoxW     dd rva _MessageBoxW
    dd 0

  kernel_name db 'KERNEL32.DLL',0
  user_name   db 'USER32.DLL',0

  _GetStdHandle    dw 0
    db 'GetStdHandle',0
  _GetCommandLineW dw 0
    db 'GetCommandLineW',0
  _ExitProcess     dw 0
    db 'ExitProcess',0
  _MessageBoxW     dw 0
    db 'MessageBoxW',0
