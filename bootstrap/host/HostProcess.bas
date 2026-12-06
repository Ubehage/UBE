Attribute VB_Name = "HostProcess"
' Running tools as child processes (VB6 host, Target-Design 5.6): clang,
' lld-link, llvm-dlltool, or a generation of the compiler in the bootstrap
' chain. StartTool starts one; WaitTools waits for a range of started tools,
' several at once, and collects each one's exit code, output and time.
'
' Each tool runs in a job object, so that a tool that passes its time limit
' is stopped together with every process it started, and nothing is left
' running if the compiler itself ends. A tool's standard output and error go
' to one temporary file, read when the tool ends: unlike a pipe, a file
' never fills up and blocks a tool while the compiler waits for another.
Option Explicit

' One tool run. The caller fills in the first group, StartTool and WaitTools
' fill in the rest.
Public Type ToolRun
    Program As String              ' the full path of the executable
    Arguments() As String          ' Arguments(0 To ArgumentCount - 1), quoted here as needed
    ArgumentCount As Long
    Folder As String               ' the working folder; "" for the compiler's own
    TimeLimitSeconds As Long       ' 0 or less for no limit
    Started As Boolean
    Finished As Boolean
    ExitCode As Long
    TimedOut As Boolean
    Output As String               ' standard output and error, as UTF-8 text
    Milliseconds As Long
    Message As String              ' why it could not be started or waited for
    Warning As String              ' what the host could not do as intended, for the log
    Slot As Long                   ' the host's record of the running process
End Type

Private Type ProcessInformation
    Process As Long
    Thread As Long
    ProcessId As Long
    ThreadId As Long
End Type

Private Type StartupInformation
    Size As Long
    Reserved As Long
    Desktop As Long
    Title As Long
    X As Long
    Y As Long
    Width As Long
    Height As Long
    Columns As Long
    Rows As Long
    FillAttribute As Long
    Flags As Long
    ShowWindow As Integer
    ReservedSize As Integer
    ReservedData As Long
    StandardInput As Long
    StandardOutput As Long
    StandardError As Long
    AttributeList As Long          ' STARTUPINFOEXW: read only with EXTENDED_STARTUPINFO_PRESENT
End Type

Private Declare Function CreateProcessW Lib "kernel32" (ByVal Application As Long, ByVal CommandLine As Long, ByVal ProcessSecurity As Long, ByVal ThreadSecurity As Long, ByVal InheritHandles As Long, ByVal CreationFlags As Long, ByVal Environment As Long, ByVal Folder As Long, ByRef Startup As StartupInformation, ByRef Information As ProcessInformation) As Long
Private Declare Function CreateFileW Lib "kernel32" (ByVal Name As Long, ByVal Access As Long, ByVal Share As Long, ByVal Security As Long, ByVal Disposition As Long, ByVal Flags As Long, ByVal Template As Long) As Long
Private Declare Function SetHandleInformation Lib "kernel32" (ByVal Handle As Long, ByVal Mask As Long, ByVal Flags As Long) As Long
Private Declare Function CloseHandle Lib "kernel32" (ByVal Handle As Long) As Long
Private Declare Function CreateJobObjectW Lib "kernel32" (ByVal Security As Long, ByVal Name As Long) As Long
Private Declare Function SetInformationJobObject Lib "kernel32" (ByVal Job As Long, ByVal InformationClass As Long, ByRef Information As Long, ByVal Length As Long) As Long
Private Declare Function AssignProcessToJobObject Lib "kernel32" (ByVal Job As Long, ByVal Process As Long) As Long
Private Declare Function TerminateJobObject Lib "kernel32" (ByVal Job As Long, ByVal ExitCode As Long) As Long
Private Declare Function TerminateProcess Lib "kernel32" (ByVal Process As Long, ByVal ExitCode As Long) As Long
Private Declare Function ResumeThread Lib "kernel32" (ByVal Thread As Long) As Long
Private Declare Function WaitForSingleObject Lib "kernel32" (ByVal Handle As Long, ByVal Milliseconds As Long) As Long
Private Declare Function WaitForMultipleObjects Lib "kernel32" (ByVal Count As Long, ByRef Handles As Long, ByVal WaitAll As Long, ByVal Milliseconds As Long) As Long
Private Declare Function GetExitCodeProcess Lib "kernel32" (ByVal Process As Long, ByRef ExitCode As Long) As Long
Private Declare Function GetTempPathW Lib "kernel32" (ByVal Length As Long, ByVal Buffer As Long) As Long
Private Declare Function GetCurrentProcessId Lib "kernel32" () As Long
Private Declare Function GetEnvironmentVariableW Lib "kernel32" (ByVal Name As Long, ByVal Buffer As Long, ByVal Length As Long) As Long
Private Declare Function InitializeProcThreadAttributeList Lib "kernel32" (ByVal List As Long, ByVal Count As Long, ByVal Flags As Long, ByRef Size As Long) As Long
Private Declare Function UpdateProcThreadAttribute Lib "kernel32" (ByVal List As Long, ByVal Flags As Long, ByVal AttributeKind As Long, ByVal Value As Long, ByVal Size As Long, ByVal Previous As Long, ByVal ReturnSize As Long) As Long
Private Declare Sub DeleteProcThreadAttributeList Lib "kernel32" (ByVal List As Long)

Private Const GenericRead As Long = &H80000000
Private Const GenericWrite As Long = &H40000000
Private Const ShareRead As Long = 1
Private Const ShareWrite As Long = 2
Private Const ShareDelete As Long = 4
Private Const CreateAlways As Long = 2
Private Const OpenExisting As Long = 3
Private Const AttributeTemporary As Long = &H100
Private Const InvalidHandle As Long = -1
Private Const HandleFlagInherit As Long = 1
Private Const StartUseStandardHandles As Long = &H100
Private Const CreateSuspended As Long = 4
Private Const CreateNoWindow As Long = &H8000000
Private Const ExtendedStartupInfoPresent As Long = &H80000
Private Const ThreadAttributeHandleList As Long = &H20002
Private Const JobExtendedLimitInformation As Long = 9
Private Const JobKillOnClose As Long = &H2000
' JOBOBJECT_EXTENDED_LIMIT_INFORMATION is 112 bytes in a 32-bit process;
' LimitFlags is its fifth 32-bit word.
Private Const JobLimitWords As Long = 28
Private Const JobLimitFlagsWord As Long = 4
Private Const WaitTimeout As Long = &H102
Private Const WaitFailed As Long = -1
Private Const MaximumWaitObjects As Long = 64
Private Const Infinite As Long = -1
Private Const ExitTimedOut As Long = 1

' What the host keeps about a running tool, by slot.
Private SlotUsed() As Boolean
Private SlotProcess() As Long
Private SlotJob() As Long
Private SlotOutput() As Long
Private SlotOutputPath() As String
Private SlotStart() As Long
Private SlotCount As Long
Private OutputNumber As Long

' Starts a tool. Returns False, with Run.Message, when it cannot be started.
Public Function StartTool(Run As ToolRun) As Boolean
    Dim Startup As StartupInformation
    Dim Information As ProcessInformation
    Dim CommandLine As String
    Dim Index As Long
    Dim Slot As Long
    Dim OutputPath As String
    Dim Output As Long
    Dim NoInput As Long
    Dim Job As Long
    Dim Failure As Long
    Dim Limits(0 To JobLimitWords - 1) As Long
    Dim Folder As String
    Dim Flags As Long
    Dim Inherited(0 To 1) As Long
    Dim InheritedCount As Long
    Dim AttributeBytes() As Byte
    Dim AttributeSize As Long
    Dim ListReady As Boolean
    Run.Started = False
    Run.Finished = False
    Run.TimedOut = False
    Run.ExitCode = 0
    Run.Output = ""
    Run.Message = ""
    Run.Warning = ""
    Run.Milliseconds = 0
    Run.Slot = 0
    CommandLine = QuoteArgument(Run.Program)
    For Index = 0 To Run.ArgumentCount - 1
        CommandLine = CommandLine & " " & QuoteArgument(Run.Arguments(Index))
    Next
    Folder = TemporaryFolder()
    If Len(Folder) = 0 Then
        Run.Message = "cannot start " & Run.Program & ": Windows did not give the temporary folder for its output (" & HostFiles.SystemMessage(Err.LastDllError) & ")"
        Exit Function
    End If
    OutputNumber = OutputNumber + 1
    OutputPath = Folder & "ube-tool-" & GetCurrentProcessId() & "-" & OutputNumber & ".txt"
    Output = CreateFileW(StrPtr(OutputPath), GenericWrite, ShareRead Or ShareWrite Or ShareDelete, 0, CreateAlways, AttributeTemporary, 0)
    If Output = InvalidHandle Then
        Run.Message = "cannot create the output file " & OutputPath & " for " & Run.Program & ": " & HostFiles.SystemMessage(Err.LastDllError)
        Exit Function
    End If
    NoInput = CreateFileW(StrPtr("NUL"), GenericRead, ShareRead Or ShareWrite, 0, OpenExisting, 0, 0)
    ' The handles are inheritable only while this process is created, so no
    ' other tool inherits them. The seed starts tools from one thread.
    SetHandleInformation Output, HandleFlagInherit, HandleFlagInherit
    If NoInput <> InvalidHandle Then SetHandleInformation NoInput, HandleFlagInherit, HandleFlagInherit
    Startup.Flags = StartUseStandardHandles
    Startup.StandardOutput = Output
    Startup.StandardError = Output
    If NoInput <> InvalidHandle Then Startup.StandardInput = NoInput
    ' The tool inherits only these two handles (PROC_THREAD_ATTRIBUTE_HANDLE_LIST),
    ' not every inheritable handle of the compiler: a pipe its own caller gave
    ' it, held open by a tool, would keep that caller waiting for its end.
    Inherited(0) = Output
    InheritedCount = 1
    If NoInput <> InvalidHandle Then
        Inherited(1) = NoInput
        InheritedCount = 2
    End If
    Flags = CreateSuspended Or CreateNoWindow
    Startup.Size = LenB(Startup) - 4
    InitializeProcThreadAttributeList 0, 1, 0, AttributeSize
    If AttributeSize > 0 Then
        ReDim AttributeBytes(0 To AttributeSize - 1)
        If InitializeProcThreadAttributeList(VarPtr(AttributeBytes(0)), 1, 0, AttributeSize) <> 0 Then
            ListReady = True
            If UpdateProcThreadAttribute(VarPtr(AttributeBytes(0)), 0, ThreadAttributeHandleList, VarPtr(Inherited(0)), 4 * InheritedCount, 0, 0) <> 0 Then
                Startup.AttributeList = VarPtr(AttributeBytes(0))
                Startup.Size = LenB(Startup)
                Flags = Flags Or ExtendedStartupInfoPresent
            End If
        End If
    End If
    If Startup.AttributeList = 0 Then Run.Warning = "Windows refused the list of handles for " & Run.Program & ", so it inherits every inheritable handle of the compiler."
    Index = CreateToolProcess(Run, CommandLine, Flags, Startup, Information, Failure)
    If Index = 0 And Startup.AttributeList <> 0 Then
        ' Windows refused the process with the list of handles: one more try
        ' without it, the tool then inheriting every inheritable handle.
        Startup.AttributeList = 0
        Startup.Size = LenB(Startup) - 4
        Flags = Flags And Not ExtendedStartupInfoPresent
        Index = CreateToolProcess(Run, CommandLine, Flags, Startup, Information, Failure)
        If Index <> 0 Then Run.Warning = "Windows refused to start " & Run.Program & " with a list of handles, so it inherits every inheritable handle of the compiler."
    End If
    If ListReady Then DeleteProcThreadAttributeList VarPtr(AttributeBytes(0))
    SetHandleInformation Output, HandleFlagInherit, 0
    If NoInput <> InvalidHandle Then CloseHandle NoInput
    If Index = 0 Then
        Run.Message = "cannot start " & Run.Program & ": " & HostFiles.SystemMessage(Failure)
        CloseHandle Output
        DeleteTemporary OutputPath
        Exit Function
    End If
    ' A job that ends every process in it when its last handle closes. Should
    ' Windows refuse the job, the tool still runs, a time limit ends only the
    ' tool's own process, and Run.Warning says so.
    Job = CreateJobObjectW(0, 0)
    If Job = 0 Then
        Failure = Err.LastDllError
    Else
        Limits(JobLimitFlagsWord) = JobKillOnClose
        If SetInformationJobObject(Job, JobExtendedLimitInformation, Limits(0), 4 * JobLimitWords) = 0 Then
            Failure = Err.LastDllError
            CloseHandle Job
            Job = 0
        ElseIf AssignProcessToJobObject(Job, Information.Process) = 0 Then
            Failure = Err.LastDllError
            CloseHandle Job
            Job = 0
        End If
    End If
    If Job = 0 Then
        If Len(Run.Warning) > 0 Then Run.Warning = Run.Warning & " "
        Run.Warning = Run.Warning & "Windows refused the job object for " & Run.Program & " (" & HostFiles.SystemMessage(Failure) & "), so a time-out ends only its own process, not the processes it started."
    End If
    ResumeThread Information.Thread
    CloseHandle Information.Thread
    Slot = FreeSlot()
    SlotProcess(Slot) = Information.Process
    SlotJob(Slot) = Job
    SlotOutput(Slot) = Output
    SlotOutputPath(Slot) = OutputPath
    SlotStart(Slot) = HostClock.Milliseconds()
    Run.Slot = Slot
    Run.Started = True
    StartTool = True
End Function

' Creates a tool's process, suspended, in its working folder. Returns
' CreateProcessW's result, and Windows' error in Failure.
Private Function CreateToolProcess(Run As ToolRun, CommandLine As String, ByVal Flags As Long, Startup As StartupInformation, Information As ProcessInformation, Failure As Long) As Long
    If Len(Run.Folder) > 0 Then
        CreateToolProcess = CreateProcessW(StrPtr(Run.Program), StrPtr(CommandLine), 0, 0, 1, Flags, 0, StrPtr(Run.Folder), Startup, Information)
    Else
        CreateToolProcess = CreateProcessW(StrPtr(Run.Program), StrPtr(CommandLine), 0, 0, 1, Flags, 0, 0, Startup, Information)
    End If
    Failure = Err.LastDllError
End Function

' Waits until every started, unfinished tool in Runs(First To Last) has
' ended or passed its time limit, and fills in its results. A tool past its
' time limit is stopped and marked TimedOut. Returns False when Windows
' cannot wait; the tools still running are then stopped and their Message
' says why.
Public Function WaitTools(Runs() As ToolRun, ByVal First As Long, ByVal Last As Long) As Boolean
    Dim Handles(0 To MaximumWaitObjects - 1) As Long
    Dim Owners(0 To MaximumWaitObjects - 1) As Long
    Dim Count As Long
    Dim Index As Long
    Dim Wait As Long
    Dim Remaining As Long
    Dim Result As Long
    Dim Failure As Long
    Do
        Count = 0
        Wait = Infinite
        For Index = First To Last
            If Runs(Index).Started And Not Runs(Index).Finished And Count < MaximumWaitObjects Then
                Handles(Count) = SlotProcess(Runs(Index).Slot)
                Owners(Count) = Index
                Count = Count + 1
                If Runs(Index).TimeLimitSeconds > 0 Then
                    Remaining = RemainingMilliseconds(Runs(Index))
                    If Wait = Infinite Or Remaining < Wait Then Wait = Remaining
                End If
            End If
        Next
        If Count = 0 Then Exit Do
        Result = WaitForMultipleObjects(Count, Handles(0), 0, Wait)
        ' Read now: the calls of FinishRun below change Windows' last error.
        Failure = Err.LastDllError
        If Result >= 0 And Result < Count Then
            FinishRun Runs(Owners(Result)), False
        ElseIf Result = WaitTimeout Then
            For Index = 0 To Count - 1
                If Runs(Owners(Index)).TimeLimitSeconds > 0 Then
                    If RemainingMilliseconds(Runs(Owners(Index))) = 0 Then FinishRun Runs(Owners(Index)), True
                End If
            Next
        Else
            For Index = 0 To Count - 1
                FinishRun Runs(Owners(Index)), True
                Runs(Owners(Index)).Message = "Windows could not wait for " & Runs(Owners(Index)).Program & ": " & HostFiles.SystemMessage(Failure)
            Next
            Exit Function
        End If
    Loop
    WaitTools = True
End Function

' Milliseconds left before a run passes its time limit, never below 0.
Private Function RemainingMilliseconds(Run As ToolRun) As Long
    Dim Elapsed As Long
    Dim Limit As Long
    Elapsed = HostClock.Milliseconds() - SlotStart(Run.Slot)
    If Run.TimeLimitSeconds > 2147483 Then Limit = 2147483647 Else Limit = Run.TimeLimitSeconds * 1000
    If Elapsed >= Limit Then
        RemainingMilliseconds = 0
    Else
        RemainingMilliseconds = Limit - Elapsed
    End If
End Function

' Ends a run: stops it first when Stop is True, then collects its exit code,
' time and output and frees its slot.
Private Sub FinishRun(Run As ToolRun, ByVal StopIt As Boolean)
    Dim Slot As Long
    Dim Bytes() As Byte
    Dim Count As Long
    Dim Message As String
    Slot = Run.Slot
    If StopIt Then
        If SlotJob(Slot) <> 0 Then
            TerminateJobObject SlotJob(Slot), ExitTimedOut
        Else
            TerminateProcess SlotProcess(Slot), ExitTimedOut
        End If
        WaitForSingleObject SlotProcess(Slot), 10000
        Run.TimedOut = True
    End If
    If GetExitCodeProcess(SlotProcess(Slot), Run.ExitCode) = 0 Then Run.ExitCode = -1
    Run.Milliseconds = HostClock.Milliseconds() - SlotStart(Slot)
    CloseHandle SlotProcess(Slot)
    ' Closing the job ends any process the tool left running.
    If SlotJob(Slot) <> 0 Then CloseHandle SlotJob(Slot)
    CloseHandle SlotOutput(Slot)
    If HostFiles.ReadAllBytes(SlotOutputPath(Slot), Bytes, Count, Message) Then
        Run.Output = HostText.DecodeBytes(Bytes, 0, Count, 65001)
    Else
        Run.Output = "(the output could not be read: " & Message & ")"
    End If
    DeleteTemporary SlotOutputPath(Slot)
    SlotUsed(Slot) = False
    Run.Finished = True
    Run.Slot = 0
End Sub

' A free slot for a new tool, growing the tables when all are in use.
Private Function FreeSlot() As Long
    Dim Slot As Long
    For Slot = 1 To SlotCount
        If Not SlotUsed(Slot) Then Exit For
    Next
    If Slot > SlotCount Then
        SlotCount = SlotCount + 8
        ReDim Preserve SlotUsed(1 To SlotCount)
        ReDim Preserve SlotProcess(1 To SlotCount)
        ReDim Preserve SlotJob(1 To SlotCount)
        ReDim Preserve SlotOutput(1 To SlotCount)
        ReDim Preserve SlotOutputPath(1 To SlotCount)
        ReDim Preserve SlotStart(1 To SlotCount)
    End If
    SlotUsed(Slot) = True
    FreeSlot = Slot
End Function

' Deletes a temporary output file; a failure only leaves it behind.
Private Sub DeleteTemporary(Path As String)
    Dim Ignored As String
    HostFiles.DeleteOwnFile Path, Ignored
End Sub

' The user's temporary folder, ending in a separator, or "" when Windows
' does not give it (never the current folder, which may be a repository).
Private Function TemporaryFolder() As String
    Dim Buffer As String
    Dim Length As Long
    Buffer = String$(32768, vbNullChar)
    Length = GetTempPathW(32768, StrPtr(Buffer))
    If Length <= 0 Or Length >= 32768 Then
        TemporaryFolder = ""
    Else
        TemporaryFolder = Left$(Buffer, Length)
        If Right$(TemporaryFolder, 1) <> "\" Then TemporaryFolder = TemporaryFolder & "\"
    End If
End Function

' The value of an environment variable, or "" when it is not set.
Public Function EnvironmentValue(Name As String) As String
    Dim Buffer As String
    Dim Length As Long
    Length = GetEnvironmentVariableW(StrPtr(Name), 0, 0)
    If Length <= 1 Then Exit Function
    Buffer = String$(Length, vbNullChar)
    Length = GetEnvironmentVariableW(StrPtr(Name), StrPtr(Buffer), Length)
    If Length <= 0 Or Length > Len(Buffer) Then Exit Function
    EnvironmentValue = Left$(Buffer, Length)
End Function

' One argument written so that the program's start-up code (and
' CommandLineToArgvW) reads it back unchanged: quoted when it is empty or
' holds a space, tab or quote; a quote escaped with a backslash; backslashes
' doubled where they come before a quote or the closing quote.
Private Function QuoteArgument(Argument As String) As String
    Dim Position As Long
    Dim Character As String
    Dim Backslashes As Long
    Dim Result As String
    If Len(Argument) > 0 And InStr(Argument, " ") = 0 And InStr(Argument, vbTab) = 0 And InStr(Argument, """") = 0 Then
        QuoteArgument = Argument
        Exit Function
    End If
    Result = """"
    For Position = 1 To Len(Argument)
        Character = Mid$(Argument, Position, 1)
        If Character = "\" Then
            Backslashes = Backslashes + 1
        ElseIf Character = """" Then
            Result = Result & String$(2 * Backslashes + 1, "\") & """"
            Backslashes = 0
        Else
            Result = Result & String$(Backslashes, "\") & Character
            Backslashes = 0
        End If
    Next
    QuoteArgument = Result & String$(2 * Backslashes, "\") & """"
End Function
