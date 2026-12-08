Attribute VB_Name = "ProcessLife"
' The start and end of a program's process on Windows. Every program ends
' here: the compiler's entry procedure calls Main, then ProcessEnd with
' Main's value as the exit code.
Option Explicit

Private Declare Sub ExitProcess Lib "kernel32" (ByVal ExitCode As Long)

' Ends the process with an exit code.
Public Sub ProcessEnd(ByVal ExitCode As Long)
    ExitProcess ExitCode
End Sub
