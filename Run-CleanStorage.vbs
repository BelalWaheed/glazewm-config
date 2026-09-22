' Run-CleanStorage.vbs - Silent Clean-Storage Launcher
' Dynamically resolves script directory and pwsh.exe location.
' Executes silently via wscript.exe with 0 console allocations.

Option Explicit
Dim objShell, objFSO, scriptDir, targetScript, pwshExe

Set objShell = CreateObject("WScript.Shell")
Set objFSO = CreateObject("Scripting.FileSystemObject")

scriptDir = objFSO.GetParentFolderName(WScript.ScriptFullName)
targetScript = objFSO.BuildPath(scriptDir, "Clean-Storage.ps1")

Function ResolvePwsh()
    Dim envPath, pathDirs, d, testPath, candidates, c

    ' a) Check if pwsh.exe is in PATH
    envPath = objShell.ExpandEnvironmentStrings("%PATH%")
    pathDirs = Split(envPath, ";")
    For Each d In pathDirs
        If Trim(d) <> "" Then
            testPath = Trim(d)
            If Right(testPath, 1) = "\" Then
                testPath = testPath & "pwsh.exe"
            Else
                testPath = testPath & "\pwsh.exe"
            End If
            If objFSO.FileExists(testPath) Then
                ResolvePwsh = testPath
                Exit Function
            End If
        End If
    Next

    ' b) Check C:\Program Files\PowerShell\7\pwsh.exe
    ' c) Check C:\Program Files (x86)\PowerShell\7\pwsh.exe
    ' d) Check D:\apps\7\pwsh.exe
    candidates = Array( _
        "C:\Program Files\PowerShell\7\pwsh.exe", _
        "C:\Program Files (x86)\PowerShell\7\pwsh.exe", _
        "D:\apps\7\pwsh.exe" _
    )
    For Each c In candidates
        If objFSO.FileExists(c) Then
            ResolvePwsh = c
            Exit Function
        End If
    Next

    ' e) Fallback to powershell.exe
    ResolvePwsh = "powershell.exe"
End Function

pwshExe = ResolvePwsh()
objShell.Run """" & pwshExe & """ -NoProfile -WindowStyle Hidden -File """ & targetScript & """", 0, False
