format MS64 COFF

section '.rsrc' data readable

dd rva my_data

my_data:
dd 12345678h
