import struct
import ctypes
from ctypes import wintypes
import sys
import os

kernel32 = ctypes.windll.kernel32

BeginUpdateResourceW = kernel32.BeginUpdateResourceW
BeginUpdateResourceW.argtypes = [wintypes.LPCWSTR, wintypes.BOOL]
BeginUpdateResourceW.restype = wintypes.HANDLE

UpdateResourceW = kernel32.UpdateResourceW
UpdateResourceW.argtypes = [
    wintypes.HANDLE,
    wintypes.LPCWSTR,
    wintypes.LPCWSTR,
    wintypes.WORD,
    ctypes.c_void_p,
    wintypes.DWORD
]
UpdateResourceW.restype = wintypes.BOOL

EndUpdateResourceW = kernel32.EndUpdateResourceW
EndUpdateResourceW.argtypes = [wintypes.HANDLE, wintypes.BOOL]
EndUpdateResourceW.restype = wintypes.BOOL

def embed_ico(exe_path, ico_path):
    with open(ico_path, 'rb') as f:
        ico_data = f.read()

    reserved, ico_type, count = struct.unpack('<HHH', ico_data[:6])
    if ico_type != 1:
        raise ValueError('Not an ICO file')

    entries = []
    offset = 6
    for i in range(count):
        width, height, colors, res, planes, bpp, size, img_offset = struct.unpack('<BBBBHHII', ico_data[offset:offset+16])
        entries.append({
            'width': width, 'height': height, 'colors': colors, 'res': res,
            'planes': planes, 'bpp': bpp, 'size': size, 'offset': img_offset, 'id': i + 1
        })
        offset += 16

    hUpdate = BeginUpdateResourceW(exe_path, False)
    if not hUpdate:
        raise RuntimeError(f'BeginUpdateResourceW failed: {ctypes.GetLastError()}')

    # 1. Update individual RT_ICON (3)
    RT_ICON = wintypes.LPCWSTR(3)
    for entry in entries:
        img_bytes = ico_data[entry['offset']:entry['offset'] + entry['size']]
        buf = ctypes.create_string_buffer(img_bytes)
        res_id = wintypes.LPCWSTR(entry['id'])
        ok = UpdateResourceW(hUpdate, RT_ICON, res_id, 0, ctypes.cast(buf, ctypes.c_void_p), entry['size'])
        if not ok:
            print(f"Failed to write RT_ICON {entry['id']}: {ctypes.GetLastError()}")

    # 2. Update RT_GROUP_ICON (14)
    # GRPICONDIR structure: idReserved (2), idType (2), idCount (2)
    # GRPICONDIRENTRY structure: bWidth (1), bHeight (1), bColorCount (1), bReserved (1), wPlanes (2), wBitCount (2), dwBytesInRes (4), nID (2) -> 14 bytes each
    RT_GROUP_ICON = wintypes.LPCWSTR(14)
    grp_header = struct.pack('<HHH', reserved, ico_type, count)
    grp_entries = b''
    for entry in entries:
        grp_entries += struct.pack(
            '<BBBBHHIH',
            entry['width'],
            entry['height'],
            entry['colors'],
            entry['res'],
            entry['planes'],
            entry['bpp'],
            entry['size'],
            entry['id']
        )

    grp_data = grp_header + grp_entries
    grp_buf = ctypes.create_string_buffer(grp_data)
    ok = UpdateResourceW(hUpdate, RT_GROUP_ICON, wintypes.LPCWSTR(1), 0, ctypes.cast(grp_buf, ctypes.c_void_p), len(grp_data))
    if not ok:
        print(f"Failed to write RT_GROUP_ICON: {ctypes.GetLastError()}")

    if not EndUpdateResourceW(hUpdate, False):
        raise RuntimeError(f'EndUpdateResourceW failed: {ctypes.GetLastError()}')
    print('PE icon resource injected successfully!')

if __name__ == '__main__':
    target_exe = sys.argv[1] if len(sys.argv) > 1 else 'D:/PROYECTOS IA/NEUTRO_Switcher/bin/neutro-switcher-browser.exe'
    target_ico = sys.argv[2] if len(sys.argv) > 2 else 'D:/PROYECTOS IA/NEUTRO_Switcher/logo.ico'
    embed_ico(target_exe, target_ico)
