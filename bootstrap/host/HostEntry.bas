Attribute VB_Name = "HostEntry"
' The VB6 host's start: reads the command line, runs the compiler and ends
' the process with its exit code. Any VB6 run-time error is a bug in the
' compiler; it is reported as an internal compiler error with exit code 3.
Option Explicit

Private Declare Function GetCommandLineW Lib "kernel32" () As Long
Private Declare Function CommandLineToArgvW Lib "shell32" (ByVal CommandLine As Long, NumberOfArguments As Long) As Long
Private Declare Function LocalFree Lib "kernel32" (ByVal Memory As Long) As Long
Private Declare Sub ExitProcess Lib "kernel32" (ByVal ExitCode As Long)

Sub Main()
    Dim Arguments() As String
    Dim Count As Long
    Dim ExitCode As Long
    On Error GoTo Failed
    ReadArguments Arguments, Count
    ExitCode = CompilerCommand.Run(Arguments, Count)
    ExitProcess ExitCode
    Exit Sub
Failed:
    If Err.Number = 7 Then
        HostConsole.WriteError "error: the compiler ran out of memory (in " & CompilerCommand.CurrentPhase() & ")" & vbCrLf
    Else
        HostConsole.WriteError "internal compiler error " & CStr(Err.Number) & ": " & Err.Description & " (in " & CompilerCommand.CurrentPhase() & ")" & vbCrLf
    End If
    ExitProcess 3
End Sub

' The arguments after the program's own name, split as Windows splits them.
Private Sub ReadArguments(Arguments() As String, Count As Long)
    Dim List As Long
    Dim Total As Long
    Dim Index As Long
    Dim Address As Long
    List = CommandLineToArgvW(GetCommandLineW(), Total)
    Count = 0
    If Total > 1 Then
        ReDim Arguments(0 To Total - 2)
        For Index = 1 To Total - 1
            HostMemory.CopyToLong Address, List + Index * 4, 4
            Arguments(Index - 1) = HostMemory.TextAt(Address)
        Next
        Count = Total - 1
    Else
        ReDim Arguments(0 To 0)
    End If
    If List <> 0 Then LocalFree List
End Sub
