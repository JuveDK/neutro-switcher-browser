format PE console 4.0
entry start

section '.text' code readable executable

start:
    push    0
    push    sz_title
    push    sz_msg1
    push    0
    call    [MessageBoxW]

    push    0
    call    [ExitProcess]

section '.data' data readable writeable
sz_title du 'DEBUG',0
sz_msg1  du 'Llego a start',0

section '.idata' import data readable writeable
  dd 0,0,0,rva user_name,rva user_table
  dd 0,0,0,rva kernel_name,rva kernel_table
  dd 0,0,0,0,0

  user_table:
    MessageBoxW dd rva _MessageBoxW
    dd 0

  kernel_table:
    ExitProcess dd rva _ExitProcess
    dd 0

  user_name   db 'USER32.DLL',0
  kernel_name db 'KERNEL32.DLL',0

  _MessageBoxW dw 0
    db 'MessageBoxW',0
  _ExitProcess dw 0
    db 'ExitProcess',0
