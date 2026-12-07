#!/usr/bin/env python3
"""
Herramienta de Diagnostico y Verificacion de Navegadores y Perfiles
Inspecciona el Registro de Windows y las carpetas de datos de usuario.
"""
import os
import winreg
import json
import glob

def get_default_progid():
    key_path = r"Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice"
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key_path) as k:
            val, _ = winreg.QueryValueEx(k, "ProgId")
            return val
    except Exception as e:
        return f"<Error al leer ProgId: {e}>"

def inspect_chromium_profiles(user_data_path):
    local_state = os.path.join(user_data_path, "Local State")
    if not os.path.isfile(local_state):
        return []
    try:
        with open(local_state, "r", encoding="utf-8", errors="ignore") as f:
            data = json.load(f)
        info_cache = data.get("profile", {}).get("info_cache", {})
        profiles = []
        for dir_name, pinfo in info_cache.items():
            name = pinfo.get("name", dir_name)
            profiles.append({"dir": dir_name, "name": name})
        return profiles
    except Exception as e:
        return [{"error": str(e)}]

def inspect_firefox_profiles(app_data_path):
    ini_path = os.path.join(app_data_path, "Mozilla", "Firefox", "profiles.ini")
    if not os.path.isfile(ini_path):
        return []
    profiles = []
    try:
        with open(ini_path, "r", encoding="utf-8", errors="ignore") as f:
            current_name = None
            current_path = None
            for line in f:
                line = line.strip()
                if line.startswith("[Profile"):
                    if current_name:
                        profiles.append({"name": current_name, "path": current_path})
                    current_name = None
                    current_path = None
                elif line.startswith("Name="):
                    current_name = line.split("=", 1)[1].strip()
                elif line.startswith("Path="):
                    current_path = line.split("=", 1)[1].strip()
            if current_name:
                profiles.append({"name": current_name, "path": current_path})
    except Exception as e:
        profiles.append({"error": str(e)})
    return profiles

def main():
    print("====================================================================")
    print("      NEUTRO SWITCHER - DIAGNÓSTICO DE NAVEGADORES Y REGISTRO       ")
    print("====================================================================")
    print(f"\n[+] Navegador predeterminado actual en Windows (ProgId):")
    print(f"    --> {get_default_progid()}\n")

    local_app = os.environ.get("LOCALAPPDATA", "")
    app_data = os.environ.get("APPDATA", "")
    prog_files = os.environ.get("ProgramFiles", "")
    prog_files_x86 = os.environ.get("ProgramFiles(x86)", "")

    browsers = [
        ("Google Chrome", [
            os.path.join(prog_files, r"Google\Chrome\Application\chrome.exe"),
            os.path.join(local_app, r"Google\Chrome\Application\chrome.exe"),
        ], os.path.join(local_app, r"Google\Chrome\User Data"), "chromium"),
        
        ("Microsoft Edge", [
            os.path.join(prog_files_x86, r"Microsoft\Edge\Application\msedge.exe"),
            os.path.join(prog_files, r"Microsoft\Edge\Application\msedge.exe"),
        ], os.path.join(local_app, r"Microsoft\Edge\User Data"), "chromium"),

        ("Opera", [
            r"D:\Opera\opera.exe",
            r"D:\OPERA\opera.exe",
            os.path.join(local_app, r"Programs\Opera\launcher.exe"),
            os.path.join(prog_files, r"Opera\launcher.exe"),
        ], os.path.join(app_data, r"Opera Software\Opera Stable"), "chromium"),

        ("Opera Air / GX", [
            os.path.join(local_app, r"Programs\Opera Air\launcher.exe"),
            os.path.join(prog_files, r"Opera Air\launcher.exe"),
        ], os.path.join(app_data, r"Opera Software\Opera Air Stable"), "chromium"),

        ("Mozilla Firefox", [
            os.path.join(prog_files, r"Mozilla Firefox\firefox.exe"),
            os.path.join(prog_files_x86, r"Mozilla Firefox\firefox.exe"),
        ], app_data, "firefox"),

        ("Brave Browser", [
            os.path.join(local_app, r"BraveSoftware\Brave-Browser\Application\brave.exe"),
            os.path.join(prog_files, r"BraveSoftware\Brave-Browser\Application\brave.exe"),
        ], os.path.join(local_app, r"BraveSoftware\Brave-Browser\User Data"), "chromium"),
    ]

    for name, exe_candidates, data_path, b_type in browsers:
        found_exe = None
        for cand in exe_candidates:
            if cand and os.path.isfile(cand):
                found_exe = cand
                break
        
        status = "INSTALADO" if found_exe else "NO DETECTADO"
        print(f"[*] {name}: [{status}]")
        if found_exe:
            print(f"    Ejecutable: {found_exe}")
            if b_type == "chromium":
                profs = inspect_chromium_profiles(data_path)
            elif b_type == "firefox":
                profs = inspect_firefox_profiles(data_path)
            else:
                profs = []
            
            if profs:
                print(f"    Perfiles detectados ({len(profs)}):")
                for p in profs:
                    print(f"      - {p}")
            else:
                print("    Perfiles: Ninguno o perfil por defecto.")
        print()

if __name__ == "__main__":
    main()
