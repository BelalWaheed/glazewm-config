' Restart-Zebar.vbs - Silent Zebar Restarter
' Executes silently via wscript.exe with 0 console window allocations or log popups.

Option Explicit
Dim objShell, objFSO, zebarPath

Set objShell = CreateObject("WScript.Shell")
Set objFSO = CreateObject("Scripting.FileSystemObject")

Function ResolveZebar()
    Dim envPath, pathDirs, d, testPath, candidates, c

    ' 1. Check if zebar.exe is in PATH
    envPath = objShell.ExpandEnvironmentStrings("%PATH%")
    pathDirs = Split(envPath, ";")
    For Each d In pathDirs
        If Trim(d) <> "" Then
            testPath = Trim(d)
            If Right(testPath, 1) = "\" Then
                testPath = testPath & "zebar.exe"
            Else
                testPath = testPath & "\zebar.exe"
            End If
            If objFSO.FileExists(testPath) Then
                ResolveZebar = testPath
                Exit Function
            End If
        End If
    Next

    ' 2. Check standard installation directories
    candidates = Array( _
        "C:\Program Files\glzr.io\Zebar\zebar.exe", _
        objShell.ExpandEnvironmentStrings("%LOCALAPPDATA%\Programs\glzr.io\Zebar\zebar.exe"), _
        "C:\Program Files (x86)\glzr.io\Zebar\zebar.exe" _
    )
    For Each c In candidates
        If objFSO.FileExists(c) Then
            ResolveZebar = c
            Exit Function
        End If
    Next

    ' 3. Fallback to PATH invocation
    ResolveZebar = "zebar"
End Function

zebarPath = ResolveZebar()

' Terminate existing Zebar process silently (0 = vbHide, True = wait for completion)
On Error Resume Next
objShell.Run "taskkill /IM zebar.exe /F", 0, True
On Error GoTo 0

' Brief delay to ensure OS releases file locks
WScript.Sleep 350

' Launch fresh Zebar instance silently in the background
objShell.Run """" & zebarPath & """", 0, False
