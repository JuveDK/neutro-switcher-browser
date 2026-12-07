Set fso = CreateObject("Scripting.FileSystemObject")
scriptPath = fso.GetParentFolderName(WScript.ScriptFullName)
Set WshShell = CreateObject("WScript.Shell")

ps1Path = fso.BuildPath(scriptPath, "NEUTROSwitcherBrowser.ps1")

If WScript.Arguments.Count = 0 Then
    cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File """ & ps1Path & """"
    WshShell.Run cmd, 0, False
Else
    cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File """ & ps1Path & """ -DispatchUrl """ & WScript.Arguments(0) & """"
    WshShell.Run cmd, 0, False
End If

