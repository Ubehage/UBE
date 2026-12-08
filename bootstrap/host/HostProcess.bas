Attribute VB_Name = "HostProcess"
' Runs the tools (clang, lld-link, llvm-dlltool) for the VB6 host, hidden,
' with a time limit, collecting their output and exit code. Output is read
' while the tool runs, so a tool with much output never blocks on a full pipe.
Option Explicit

Private Type SecurityAttributes
    Length As Long
    Descriptor As Long
    InheritHandle As Long
End Type

Private Type StartupInformation
    Size As Long
    Reserved As Long
    Desktop As Long
    Title As Long
    X As Long
    Y As Long
    XSize As Long
    YSize As Long
    XCountChars As Long
    YCountChars As Long
    FillAttribute As Long
    Flags As Long
    ShowWindow As Integer
    Reserved2Size As Integer
    Reserved2 As Long
    StandardInput As Long
    StandardOutput As Long
    StandardError As Long
End Type

Private Type ProcessInformation
    Process As Long
    Thread As Long
    ProcessId As Long
    ThreadId As Long
End Type

Private Declare Function CreatePipe Lib "kernel32" (ReadPipe As Long, WritePipe As Long, Attributes As SecurityAttributes, ByVal Size As Long) As Long
Private Declare Function SetHandleInformation Lib "kernel32" (ByVal Handle As Long, ByVal Mask As Long, ByVal Flags As Long) As Long
Private Declare Function CreateProcessW Lib "kernel32" (ByVal ApplicationName As Long, ByVal CommandLine As Long, ByVal ProcessAttributes As Long, ByVal ThreadAttributes As Long, ByVal InheritHandles As Long, ByVal CreationFlags As Long, ByVal Environment As Long, ByVal CurrentDirectory As Long, Startup As StartupInformation, Information As ProcessInformation) As Long
Private Declare Function PeekNamedPipe Lib "kernel32" (ByVal Pipe As Long, ByVal Buffer As Long, ByVal Size As Long, ByVal BytesRead As Long, Available As Long, ByVal LeftThisMessage As Long) As Long
Private Declare Function ReadFile Lib "kernel32" (ByVal Handle As Long, Buffer As Any, ByVal Count As Long, Done As Long, ByVal Overlapped As Long) As Long
Private Declare Function WaitForSingleObject Lib "kernel32" (ByVal Handle As Long, ByVal Milliseconds As Long) As Long
Private Declare Function GetExitCodeProcess Lib "kernel32" (ByVal Process As Long, ExitCode As Long) As Long
Private Declare Function TerminateProcess Lib "kernel32" (ByVal Process As Long, ByVal ExitCode As Long) As Long
Private Declare Function CloseHandle Lib "kernel32" (ByVal Handle As Long) As Long
Private Declare Function GetEnvironmentVariableW Lib "kernel32" (ByVal Name As Long, ByVal Buffer As Long, ByVal Size As Long) As Long
Private Declare Sub Sleep Lib "kernel32" (ByVal Milliseconds As Long)

Private Const StartfUseStdHandles As Long = &H100
Private Const StartfUseShowWindow As Long = 1
Private Const CreateNoWindow As Long = &H8000000
Private Const HandleFlagInherit As Long = 1
Private Const WaitObject0 As Long = 0

' The value of an environment variable, or "".
Public Function EnvironmentValue(Name As String) As String
    Dim Buffer As String
    Dim Length As Long
    Buffer = Space$(1024)
    Length = GetEnvironmentVariableW(StrPtr(Name), StrPtr(Buffer), 1024)
    If Length > 1024 Then
        Buffer = Space$(Length)
        Length = GetEnvironmentVariableW(StrPtr(Name), StrPtr(Buffer), Length)
    End If
    EnvironmentValue = Left$(Buffer, Length)
End Function

' Runs Program with Count arguments, hidden, for at most TimeoutMilliseconds.
' Gives its combined output and exit code. False with a message when it could
' not be started or did not end in time (it is then stopped).
Public Function RunTool(Program As String, Arguments() As String, ByVal Count As Long, ByVal TimeoutMilliseconds As Long, Output As String, ExitCode As Long, Message As String) As Boolean
    Dim CommandLine As String
    Dim Index As Long
    Dim Security As SecurityAttributes
    Dim Startup As StartupInformation
    Dim Information As ProcessInformation
    Dim ReadPipe As Long
    Dim WritePipe As Long
    Dim Collected() As Byte
    Dim CollectedCount As Long
    Dim Chunk(0 To 4095) As Byte
    Dim Available As Long
    Dim Done As Long
    Dim Started As Long
    Dim Finished As Boolean
    Dim Copy As Long

    RunTool = False
    Output = ""
    ExitCode = -1
    CommandLine = Quote(Program)
    For Index = 0 To Count - 1
        CommandLine = CommandLine & " " & Quote(Arguments(Index))
    Next

    Security.Length = Len(Security)
    Security.InheritHandle = 1
    If CreatePipe(ReadPipe, WritePipe, Security, 0) = 0 Then
        Message = HostFiles.SystemMessage()
        Exit Function
    End If
    SetHandleInformation ReadPipe, HandleFlagInherit, 0

    Startup.Size = Len(Startup)
    Startup.Flags = StartfUseStdHandles Or StartfUseShowWindow
    Startup.ShowWindow = 0
    Startup.StandardOutput = WritePipe
    Startup.StandardError = WritePipe
    If CreateProcessW(0, StrPtr(CommandLine), 0, 0, 1, CreateNoWindow, 0, 0, Startup, Information) = 0 Then
        Message = "could not start " & Program & ": " & HostFiles.SystemMessage()
        CloseHandle ReadPipe
        CloseHandle WritePipe
        Exit Function
    End If
    CloseHandle WritePipe
    CloseHandle Information.Thread

    ReDim Collected(0 To 4095)
    Started = HostClock.Milliseconds()
    Finished = False
    Do
        Available = 0
        If PeekNamedPipe(ReadPipe, 0, 0, 0, Available, 0) = 0 Then Available = 0
        If Available > 0 Then
            If Available > 4096 Then Available = 4096
            If ReadFile(ReadPipe, Chunk(0), Available, Done, 0) <> 0 And Done > 0 Then
                If CollectedCount + Done > UBound(Collected) + 1 Then ReDim Preserve Collected(0 To 2 * (CollectedCount + Done))
                For Copy = 0 To Done - 1
                    Collected(CollectedCount + Copy) = Chunk(Copy)
                Next
                CollectedCount = CollectedCount + Done
            End If
        ElseIf Finished Then
            Exit Do
        ElseIf WaitForSingleObject(Information.Process, 0) = WaitObject0 Then
            Finished = True
        ElseIf HostClock.Milliseconds() - Started > TimeoutMilliseconds Then
            TerminateProcess Information.Process, 1
            CloseHandle Information.Process
            CloseHandle ReadPipe
            Message = Program & " did not finish within " & CStr(TimeoutMilliseconds \ 1000) & " seconds and was stopped"
            Exit Function
        Else
            Sleep 2
        End If
    Loop
    GetExitCodeProcess Information.Process, ExitCode
    CloseHandle Information.Process
    CloseHandle ReadPipe
    If CollectedCount > 0 Then HostText.DecodeCodePage Collected, 0, CollectedCount, 0, Output, Message
    RunTool = True
End Function

' One argument quoted as Windows programs split their command line.
Private Function Quote(Argument As String) As String
    Dim Index As Long
    Dim Character As String
    Dim Backslashes As Long
    Dim Result As String
    If Len(Argument) > 0 And InStr(Argument, " ") = 0 And InStr(Argument, vbTab) = 0 And InStr(Argument, """") = 0 Then
        Quote = Argument
        Exit Function
    End If
    Result = """"
    For Index = 1 To Len(Argument)
        Character = Mid$(Argument, Index, 1)
        If Character = "\" Then
            Backslashes = Backslashes + 1
        ElseIf Character = """" Then
            Result = Result & String$(Backslashes * 2 + 1, "\") & """"
            Backslashes = 0
        Else
            Result = Result & String$(Backslashes, "\") & Character
            Backslashes = 0
        End If
    Next
    Quote = Result & String$(Backslashes * 2, "\") & """"
End Function

' The full path of a tool program (for example "clang"): in Folder when one
' is given, otherwise in LLVM's usual install folder or on the search path.
' "" when it is not found.
Public Function FindTool(Name As String, Folder As String) As String
    Dim FileName As String
    Dim Candidate As String
    Dim SearchPath As String
    Dim Start As Long
    Dim Finish As Long
    FindTool = ""
    FileName = Name & ".exe"
    If Len(Folder) > 0 Then
        Candidate = HostFiles.JoinPath(Folder, FileName)
        If HostFiles.FileExists(Candidate) Then FindTool = HostFiles.FullPath(Candidate)
        Exit Function
    End If
    ' The seed is a 32-bit program: its "ProgramFiles" is the x86 folder, and
    ' 64-bit LLVM is in the folder "ProgramW6432" names.
    Candidate = EnvironmentValue("ProgramW6432")
    If Len(Candidate) = 0 Then Candidate = EnvironmentValue("ProgramFiles")
    If Len(Candidate) > 0 Then
        Candidate = HostFiles.JoinPath(Candidate, "LLVM\bin\" & FileName)
        If HostFiles.FileExists(Candidate) Then
            FindTool = HostFiles.FullPath(Candidate)
            Exit Function
        End If
    End If
    SearchPath = EnvironmentValue("PATH")
    Start = 1
    Do While Start <= Len(SearchPath)
        Finish = InStr(Start, SearchPath, ";")
        If Finish = 0 Then Finish = Len(SearchPath) + 1
        If Finish > Start Then
            Candidate = Mid$(SearchPath, Start, Finish - Start)
            If Len(Candidate) >= 2 Then
                If Left$(Candidate, 1) = """" And Right$(Candidate, 1) = """" Then Candidate = Mid$(Candidate, 2, Len(Candidate) - 2)
            End If
            Candidate = HostFiles.JoinPath(Candidate, FileName)
            If HostFiles.FileExists(Candidate) Then
                FindTool = HostFiles.FullPath(Candidate)
                Exit Function
            End If
        End If
        Start = Finish + 1
    Loop
End Function
