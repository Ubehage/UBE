Attribute VB_Name = "HostEntry"
' The seed's entry point (VB6 host, Target-Design 5.6 and 5.8).
'
' Sub Main reads the command line as Windows splits it. Started without a
' project (no arguments, or only /root and /llvm), the seed runs the
' bootstrap chain; otherwise it is the compiler, with UBE.exe's command line.
' Any VB6 run-time error that reaches Main is a bug in the compiler: the
' handler reports it as an internal compiler error and the process ends with
' exit code 3. Error 7 (and 14, VB6's "Out of string space") is reported as
' running out of memory and error 28 as running out of stack. The process
' always ends through ExitProcess, so the exit code reaches the caller (M9).
Option Explicit

Private Declare Function GetCommandLineW Lib "kernel32" () As Long
Private Declare Function CommandLineToArgvW Lib "shell32" (ByVal CommandLine As Long, ByRef Count As Long) As Long
Private Declare Function LocalFree Lib "kernel32" (ByVal Memory As Long) As Long
Private Declare Function lstrlenW Lib "kernel32" (ByVal Text As Long) As Long
Private Declare Sub CopyMemory Lib "kernel32" Alias "RtlMoveMemory" (ByRef Target As Any, ByRef Source As Any, ByVal Length As Long)
Private Declare Sub ExitProcess Lib "kernel32" (ByVal ExitCode As Long)

Private Const ErrorOutOfMemory As Long = 7
Private Const ErrorOutOfStringSpace As Long = 14
Private Const ErrorOutOfStack As Long = 28

' True while the bootstrap chain runs, so that its window stays open at the end.
Private RunningChain As Boolean

' The seed's start: runs the chain or the compiler and ends the process with
' their exit code, or with 3 after an internal error.
Public Sub Main()
    Dim Arguments() As String
    Dim ExitCode As Long
    Dim FailedNumber As Long
    Dim FailedDescription As String
    On Error GoTo Failed
    ReadArguments Arguments
#If TestBuild Then
    HostWork.TakeTestFault Arguments
#End If
    If BootstrapChain.IsChainCommand(Arguments) Then
        RunningChain = True
        ExitCode = BootstrapChain.RunChain(Arguments)
    Else
        ExitCode = CompilerCommand.Run(Arguments)
    End If
    EndProcess ExitCode
    Exit Sub
Failed:
    FailedNumber = Err.Number
    FailedDescription = Err.Description
    ' Resume ends the handler, so that the report below runs under its own
    ' Resume Next: an error while reporting must not reach VB6's message box.
    Resume Report
Report:
    On Error Resume Next
    ReportInternalError FailedNumber, FailedDescription
    If RunningChain Then BootstrapChain.WriteLogAfterError FailedNumber, FailedDescription
    EndProcess CompilerCommand.ExitInternalError
End Sub

' The program's arguments, split by CommandLineToArgvW as Windows' own
' programs split them. Arguments(0) is the program as it was started; the
' rest follow, so the array always has at least one element.
Private Sub ReadArguments(Arguments() As String)
    Dim List As Long
    Dim Count As Long
    Dim Index As Long
    Dim Length As Long
    Dim Pointers() As Long
    List = CommandLineToArgvW(GetCommandLineW(), Count)
    If List = 0 Or Count < 1 Then
        ReDim Arguments(0 To 0)
        Arguments(0) = HostFiles.ExecutablePath()
        If List <> 0 Then LocalFree List
        Exit Sub
    End If
    ReDim Pointers(0 To Count - 1)
    CopyMemory Pointers(0), ByVal List, 4 * Count
    ReDim Arguments(0 To Count - 1)
    For Index = 0 To Count - 1
        Length = lstrlenW(Pointers(Index))
        If Length > 0 Then
            Arguments(Index) = String$(Length, vbNullChar)
            CopyMemory ByVal StrPtr(Arguments(Index)), ByVal Pointers(Index), 2 * Length
        End If
    Next
    LocalFree List
End Sub

' Writes the message for a run-time error that reached Main.
Private Sub ReportInternalError(ByVal Number As Long, Description As String)
    Dim Phase As String
    Phase = CompilerCommand.PhaseName(HostWork.CurrentPhase())
    If Len(Phase) = 0 Then Phase = "start-up"
    Select Case Number
    Case ErrorOutOfMemory, ErrorOutOfStringSpace
        HostConsole.WriteError "error: the compiler ran out of memory during the " & Phase & " (error " & Number & ": " & Description & ")." & vbCrLf
    Case ErrorOutOfStack
        HostConsole.WriteError "error: the compiler ran out of stack during the " & Phase & " (error " & Number & ": " & Description & ")." & vbCrLf
    Case Else
        HostConsole.WriteError "internal compiler error: error " & Number & " (" & Description & ") during the " & Phase & ", item " & HostWork.CurrentItem() & "." & vbCrLf & _
            "This is a bug in UBE. The build was stopped and its output was not written. Please report it with the command that caused it." & vbCrLf
    End Select
End Sub

' Ends the process with the exit code, first waiting for Enter when the
' bootstrap chain runs in a console window of its own.
Private Sub EndProcess(ByVal ExitCode As Long)
    If RunningChain Then HostConsole.WaitIfOwnConsole
    ExitProcess ExitCode
End Sub
