' Restart-Zebar.vbs - Silent Zebar Restarter
' Executes silently via wscript.exe with 0 console window allocations or log popups.

Option Explicit
Dim objShell, zebarPath

Set objShell = CreateObject("WScript.Shell")
zebarPath = "C:\Program Files\glzr.io\Zebar\zebar.exe"

' 1. Terminate existing Zebar process silently (0 = vbHide, True = wait for completion)
On Error Resume Next
objShell.Run "taskkill /IM zebar.exe /F", 0, True
On Error GoTo 0

' 2. Brief delay to ensure OS releases file locks
WScript.Sleep 350

' 3. Launch fresh Zebar instance silently in the background
objShell.Run """" & zebarPath & """", 0, False
