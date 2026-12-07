format MS64 COFF

public rsrc_dummy
section '.text' code readable executable
rsrc_dummy:
    ret

section '.rsrc' data readable
; Simple test
db 0,0,0,0
