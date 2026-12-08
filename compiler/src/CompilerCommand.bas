Attribute VB_Name = "CompilerCommand"
' The compiler's command line (Target-Design 5.11) and how the compiler
' finds the UBE root and LLVM (5.9). Run is the entry both hosts call: it
' reads and checks the options, finds the root, the project and the tools,
' and builds the project. The chain of the VB6 seed uses FindRoot and
' FindLlvm too.
'
' Exit codes: 0 built; 1 the program has errors; 2 the build could not run
' (a wrong command line, a missing file or tool), with its cause; 3 internal
' compiler error, reported by the host.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

Public Const ExitBuilt As Long = 0
Public Const ExitProgramErrors As Long = 1
Public Const ExitCouldNotRun As Long = 2
Public Const ExitInternalError As Long = 3

' The LLVM major version the compiler is tested with (Dependencies.md).
Public Const TestedLlvmMajor As Long = 23

Private Const DefaultTimeLimitSeconds As Long = 300
Private Const DefaultMaxErrors As Long = 100
' How long clang may take to report its version.
Private Const VersionTimeLimitSeconds As Long = 15
' The root search looks at the compiler's own folder and this many above it.
Private Const RootLevelsAbove As Long = 3
Private Const LargestLong As Long = 2147483647

' The phases of a build, as Heartbeat and an internal error name them.
Public Enum CompilerPhase
    PhaseOptionCheck = 1
    PhaseRootSearch = 2
    PhaseLlvmSearch = 3
    PhaseLoad = 4
    PhaseDecode = 5
    PhaseScan = 6
    PhaseDump = 7
    PhaseParse = 8
    PhaseCollect = 9
    PhaseDeclare = 10
    PhaseBind = 11
End Enum

' The optimisation level of /opt; OptimiseAsProject when /opt is not given.
Public Enum OptimisationLevel
    OptimiseAsProject = -1
    OptimiseNone = 0
    OptimiseSpeed = 2
    OptimiseSize = 3
End Enum

' What the command line asks for.
Public Type CommandOptions
    ProjectPath As String           ' the project file, as written
    OutputPath As String            ' /out, as written; "" for the project's own
    Optimisation As OptimisationLevel
    Jobs As Long                    ' /jobs; 0 for one per processor thread
    RootFolder As String            ' /root, as written; "" to search
    LlvmFolder As String            ' /llvm, as written; "" to search
    ShowTimings As Boolean          ' /timings
    DumpTokens As Boolean           ' /dump:tokens
    DumpSyntax As Boolean           ' /dump:syntax
    DumpSymbols As Boolean          ' /dump:symbols
    DumpBound As Boolean            ' /dump:bound
    DumpLowered As Boolean          ' /dump:lowered
    NoCache As Boolean              ' /nocache
    TimeLimitSeconds As Long        ' /timelimit, the watchdog's heartbeat limit
    MaxErrors As Long               ' /maxerrors
End Type

' Where the build's files and tools are, as full paths.
Public Type Toolchain
    RootFolder As String
    LlvmFolder As String
    ClangPath As String
    LinkerPath As String
    DllToolPath As String
    ClangVersion As String          ' as clang reports it, such as 23.1.3
End Type

' The options of the command line. Each may be given once.
Private Enum OptionKind
    OptionNone = 0
    OptionOut = 1
    OptionOpt = 2
    OptionJobs = 3
    OptionRoot = 4
    OptionLlvm = 5
    OptionTimings = 6
    OptionDumpTokens = 7
    OptionDumpSyntax = 8
    OptionDumpBound = 9
    OptionDumpLowered = 10
    OptionNoCache = 11
    OptionTimeLimit = 12
    OptionMaxErrors = 13
    OptionDumpSymbols = 14
End Enum
Private Const OptionCount As Long = 14

' Runs the compiler with the program's arguments; Arguments(0) is the
' program itself. Returns the exit code.
Public Function Run(Arguments() As String) As Long
    Dim Options As CommandOptions
    Dim Tools As Toolchain
    Dim Message As String
    Dim ProjectFile As String
    HostWork.Heartbeat PhaseOptionCheck, 0
    If UBound(Arguments) < 1 Then
        WriteUsage
        Run = ExitCouldNotRun
        Exit Function
    End If
    If Not ReadCommandLine(Arguments, Options, Message) Then
        Run = Refuse(Message)
        WriteUsage
        Exit Function
    End If
    If Not HostFiles.FullPath(Options.ProjectPath, ProjectFile, Message) Then
        Run = Refuse(Message)
        Exit Function
    End If
    If Not HostFiles.FileExists(ProjectFile) Then
        Run = Refuse("the project file was not found: " & Options.ProjectPath)
        Exit Function
    End If
    If Not CheckOutput(Options.OutputPath, Message) Then
        Run = Refuse(Message)
        Exit Function
    End If
    If Not HostWork.PhaseSucceeded(PhaseOptionCheck) Then
        Run = ExitInternalError
        Exit Function
    End If
    If Not FindRoot(Options.RootFolder, Tools.RootFolder, Message) Then
        Run = Refuse(Message)
        Exit Function
    End If
    If Not HostWork.PhaseSucceeded(PhaseRootSearch) Then
        Run = ExitInternalError
        Exit Function
    End If
    ' A build that stops at a dump writes no code and needs no LLVM.
    If Not StopsAtDump(Options) Then
        If Not FindLlvm(Options.LlvmFolder, Tools.RootFolder, Tools, Message) Then
            Run = Refuse(Message)
            Exit Function
        End If
        If Not HostWork.PhaseSucceeded(PhaseLlvmSearch) Then
            Run = ExitInternalError
            Exit Function
        End If
    End If
    ' P0: the project, the library and the bytes of every source file.
    Select Case SourceLoad.LoadBuild(Options.ProjectPath, ProjectFile, Tools.RootFolder, StopsAtDump(Options), Message)
    Case LoadCouldNotRun
        Run = Refuse(Message)
        Exit Function
    Case LoadFoundErrors
        Diagnostics.WriteDiagnostics Options.MaxErrors
        Run = ExitProgramErrors
        Exit Function
    End Select
    ' P1 and P3: text and tokens of every source file.
    If Not SourceLoad.DecodeAndScan(Message) Then
        Run = Refuse(Message)
        Exit Function
    End If
    ' A build stops after the last dump it asks for (5.11).
    If Options.DumpTokens Then
        If Not WriteDump(PhaseScan) Then
            Run = ExitInternalError
            Exit Function
        End If
        If Not (Options.DumpSyntax Or Options.DumpSymbols Or Options.DumpBound Or Options.DumpLowered) Then
            Run = FinishedBuild(Options)
            Exit Function
        End If
    End If
    ' P4: the syntax trees.
    If Not SourceLoad.ParseModules(Message) Then
        Run = Refuse(Message)
        Exit Function
    End If
    If Options.DumpSyntax Then
        If Not WriteDump(PhaseParse) Then
            Run = ExitInternalError
            Exit Function
        End If
        If Not (Options.DumpSymbols Or Options.DumpBound Or Options.DumpLowered) Then
            Run = FinishedBuild(Options)
            Exit Function
        End If
    End If
    ' P5: the names and symbols of each file.
    If Not SourceLoad.CollectModules(Message) Then
        Run = Refuse(Message)
        Exit Function
    End If
    ' P6: the build's tables, types, declared values and layouts. It runs after
    ' errors in P5 too, so that one build reports the errors of both.
    If Not SourceLoad.DeclareModules(Message) Then
        Run = Refuse(Message)
        Exit Function
    End If
    If Options.DumpSymbols Then
        If Not WriteDump(PhaseDeclare) Then
            Run = ExitInternalError
            Exit Function
        End If
        If Not (Options.DumpBound Or Options.DumpLowered) Then
            Run = FinishedBuild(Options)
            Exit Function
        End If
    End If
    If Diagnostics.ErrorCount() > 0 Then
        Run = FinishedBuild(Options)
        Exit Function
    End If
    ' P7: the bound trees. It runs only on declarations without errors.
    If Not SourceLoad.BindProcedures(Message) Then
        Run = Refuse(Message)
        Exit Function
    End If
    If Options.DumpBound Then
        If Not WriteDump(PhaseBind) Then
            Run = ExitInternalError
            Exit Function
        End If
        If Not Options.DumpLowered Then
            Run = FinishedBuild(Options)
            Exit Function
        End If
    End If
    If Diagnostics.ErrorCount() > 0 Then
        Run = FinishedBuild(Options)
        Exit Function
    End If
    ' The passes after P7 start here.
    Run = Refuse("the compiler's passes are not built yet after binding, so " & Options.ProjectPath & " was not compiled (" & _
        SourceLoad.ModuleCount(False) & " source files of the project and " & SourceLoad.ModuleCount(True) & " of the library were read)." & _
        NotBuiltText())
End Function

' The parts of the language or the library not built yet that the build uses,
' as a sentence after the refusal, or "" when it uses none.
Private Function NotBuiltText() As String
    Dim What As String
    Dim File As Long
    Dim Start As Long
    Dim Line As Long
    Dim Column As Long
    Dim Count As Long
    Count = BindCore.NotBuiltTotal(What, File, Start)
    If Count = 0 Then Exit Function
    SourceLoad.FilePosition File, Start, Line, Column
    NotBuiltText = " It uses " & Count & " parts of the language or the library that are not built yet; the first is " & _
        What & " at " & SourceLoad.FileShownPath(File) & "(" & Line & "," & Column & ")."
End Function

' Writes the dump of the pass After (PhaseScan: the tokens; PhaseParse: the
' syntax trees; PhaseDeclare: the symbols; PhaseBind: the bound trees). Returns False when the dump phase
' did not succeed.
Private Function WriteDump(ByVal After As Long) As Boolean
    HostWork.Heartbeat PhaseDump, 0
    Select Case After
    Case PhaseScan
        TokenDump.WriteTokenDump
    Case PhaseParse
        SyntaxDump.WriteSyntaxDump
    Case PhaseDeclare
        SymbolDump.WriteSymbolDump
    Case PhaseBind
        BoundDump.WriteBoundDump
    End Select
    WriteDump = HostWork.PhaseSucceeded(PhaseDump)
End Function

' Ends a build that stops here: writes its diagnostics and returns exit code 1
' when there are errors, 0 when there are none.
Private Function FinishedBuild(Options As CommandOptions) As Long
    If Diagnostics.ErrorCount() > 0 Then
        Diagnostics.WriteDiagnostics Options.MaxErrors
        FinishedBuild = ExitProgramErrors
    Else
        FinishedBuild = ExitBuilt
    End If
End Function

' Writes an error message and returns the exit code of a build that could
' not run.
Private Function Refuse(Message As String) As Long
    HostConsole.WriteError "error: " & Message & vbCrLf
    Refuse = ExitCouldNotRun
End Function

' Writes how the compiler is used.
Private Sub WriteUsage()
    Dim Lines(0 To 16) As String
    Lines(0) = "UBE compiler"
    Lines(1) = "Usage: UBE <project.UBE> [options]"
    Lines(2) = "  /out <file>          the executable to write"
    Lines(3) = "  /opt:0, /opt:2, /opt:s"
    Lines(4) = "                       no optimisation, full optimisation, optimise for size"
    Lines(5) = "  /jobs <n>            worker threads (default: one per processor thread)"
    Lines(6) = "  /root <folder>       the UBE root, the folder that holds std-lib\UBECore.UBE"
    Lines(7) = "  /llvm <folder>       the folder of clang.exe, lld-link.exe and llvm-dlltool.exe"
    Lines(8) = "  /timings             the time of each pass"
    Lines(9) = "  /dump:tokens, /dump:syntax, /dump:symbols, /dump:bound, /dump:lowered"
    Lines(10) = "                       a pass's result as text; the build stops after it"
    Lines(11) = "  /nocache             no object cache"
    Lines(12) = "  /timelimit <s>       stop when the compiler shows no progress for s seconds (default 300)"
    Lines(13) = "  /maxerrors <n>       stop after n errors (default 100)"
    Lines(14) = "Exit codes: 0 built; 1 the program has errors; 2 the build could not run;"
    Lines(15) = "3 internal compiler error."
    Lines(16) = ""
    HostConsole.WriteOut Join(Lines, vbCrLf)
End Sub

' The name of a phase, or "" for a number that is no phase.
Public Function PhaseName(ByVal Phase As Long) As String
    Select Case Phase
    Case PhaseOptionCheck
        PhaseName = "option check"
    Case PhaseRootSearch
        PhaseName = "root search"
    Case PhaseLlvmSearch
        PhaseName = "LLVM search"
    Case PhaseLoad
        PhaseName = "load"
    Case PhaseDecode
        PhaseName = "decode"
    Case PhaseScan
        PhaseName = "scan"
    Case PhaseDump
        PhaseName = "dump"
    Case PhaseParse
        PhaseName = "parse"
    Case PhaseCollect
        PhaseName = "collect"
    Case PhaseDeclare
        PhaseName = "declare"
    Case PhaseBind
        PhaseName = "bind"
    End Select
End Function

' Reads the arguments after Arguments(0) into Options. Returns False with a
' message for an unknown option, an option given twice, a missing or wrong
' value, no project or two projects, or a project that is not a .UBE file.
Public Function ReadCommandLine(Arguments() As String, Options As CommandOptions, Message As String) As Boolean
    Dim Seen(1 To OptionCount) As Boolean
    Dim Index As Long
    Dim Last As Long
    Dim Argument As String
    Dim Value As String
    Dim Kind As OptionKind
    Options.ProjectPath = ""
    Options.OutputPath = ""
    Options.Optimisation = OptimiseAsProject
    Options.Jobs = 0
    Options.RootFolder = ""
    Options.LlvmFolder = ""
    Options.ShowTimings = False
    Options.DumpTokens = False
    Options.DumpSyntax = False
    Options.DumpSymbols = False
    Options.DumpBound = False
    Options.DumpLowered = False
    Options.NoCache = False
    Options.TimeLimitSeconds = DefaultTimeLimitSeconds
    Options.MaxErrors = DefaultMaxErrors
    Last = UBound(Arguments)
    Index = 1
    Do While Index <= Last
        Argument = Arguments(Index)
        If Left$(Argument, 1) = "/" Then
            Kind = OptionKindOf(AsciiLower(Argument))
            If Kind = OptionNone Then
                Message = UnknownOptionMessage(Argument)
                Exit Function
            End If
            If Seen(Kind) Then
                Message = "the option " & OptionLabel(Kind) & " is given more than once"
                Exit Function
            End If
            Seen(Kind) = True
            If TakesValue(Kind) Then
                If Index = Last Then
                    Message = "the option " & Argument & " needs " & ValueDescription(Kind)
                    Exit Function
                End If
                Index = Index + 1
                Value = Arguments(Index)
                If Len(Value) = 0 Or Left$(Value, 1) = "/" Then
                    Message = "the option " & Argument & " needs " & ValueDescription(Kind) & ", but was followed by " & Quoted(Value)
                    Exit Function
                End If
                If Not TakeValue(Kind, Argument, Value, Options, Message) Then Exit Function
            Else
                TakeSwitch Kind, Argument, Options
            End If
        ElseIf Len(Options.ProjectPath) > 0 Then
            Message = "only one project can be built at a time, but both " & Options.ProjectPath & " and " & Quoted(Argument) & " were given"
            Exit Function
        ElseIf Len(Argument) = 0 Then
            Message = "an empty argument was given where the project file was expected"
            Exit Function
        Else
            Options.ProjectPath = Argument
        End If
        Index = Index + 1
    Loop
    If Len(Options.ProjectPath) = 0 Then
        Message = "no project file was given"
        Exit Function
    End If
    If AsciiLower(Right$(Options.ProjectPath, 4)) <> ".ube" Then
        Message = "the project file must be a .UBE file: " & Options.ProjectPath
        Exit Function
    End If
    ReadCommandLine = True
End Function

' The option an argument names, in lower case; OptionNone when it names none.
Private Function OptionKindOf(Name As String) As OptionKind
    Select Case Name
    Case "/out"
        OptionKindOf = OptionOut
    Case "/opt:0", "/opt:2", "/opt:s"
        OptionKindOf = OptionOpt
    Case "/jobs"
        OptionKindOf = OptionJobs
    Case "/root"
        OptionKindOf = OptionRoot
    Case "/llvm"
        OptionKindOf = OptionLlvm
    Case "/timings"
        OptionKindOf = OptionTimings
    Case "/dump:tokens"
        OptionKindOf = OptionDumpTokens
    Case "/dump:syntax"
        OptionKindOf = OptionDumpSyntax
    Case "/dump:symbols"
        OptionKindOf = OptionDumpSymbols
    Case "/dump:bound"
        OptionKindOf = OptionDumpBound
    Case "/dump:lowered"
        OptionKindOf = OptionDumpLowered
    Case "/nocache"
        OptionKindOf = OptionNoCache
    Case "/timelimit"
        OptionKindOf = OptionTimeLimit
    Case "/maxerrors"
        OptionKindOf = OptionMaxErrors
    Case Else
        OptionKindOf = OptionNone
    End Select
End Function

' The message for an argument that names no option, with the right forms
' where the argument starts like a known option.
Private Function UnknownOptionMessage(Argument As String) As String
    Dim Name As String
    Name = AsciiLower(Argument)
    If Left$(Name, 5) = "/opt:" Or Name = "/opt" Then
        UnknownOptionMessage = "unknown optimisation level " & Argument & "; use /opt:0, /opt:2 or /opt:s"
    ElseIf Left$(Name, 6) = "/dump:" Or Name = "/dump" Then
        UnknownOptionMessage = "unknown dump " & Argument & "; use /dump:tokens, /dump:syntax, /dump:symbols, /dump:bound or /dump:lowered"
    Else
        UnknownOptionMessage = "unknown option " & Argument
    End If
End Function

' An option's name for messages.
Private Function OptionLabel(ByVal Kind As OptionKind) As String
    Select Case Kind
    Case OptionOut
        OptionLabel = "/out"
    Case OptionOpt
        OptionLabel = "/opt"
    Case OptionJobs
        OptionLabel = "/jobs"
    Case OptionRoot
        OptionLabel = "/root"
    Case OptionLlvm
        OptionLabel = "/llvm"
    Case OptionTimings
        OptionLabel = "/timings"
    Case OptionDumpTokens
        OptionLabel = "/dump:tokens"
    Case OptionDumpSyntax
        OptionLabel = "/dump:syntax"
    Case OptionDumpSymbols
        OptionLabel = "/dump:symbols"
    Case OptionDumpBound
        OptionLabel = "/dump:bound"
    Case OptionDumpLowered
        OptionLabel = "/dump:lowered"
    Case OptionNoCache
        OptionLabel = "/nocache"
    Case OptionTimeLimit
        OptionLabel = "/timelimit"
    Case OptionMaxErrors
        OptionLabel = "/maxerrors"
    End Select
End Function

' Tells whether an option is followed by a value.
Private Function TakesValue(ByVal Kind As OptionKind) As Boolean
    Select Case Kind
    Case OptionOut, OptionJobs, OptionRoot, OptionLlvm, OptionTimeLimit, OptionMaxErrors
        TakesValue = True
    End Select
End Function

' What an option's value is, for messages.
Private Function ValueDescription(ByVal Kind As OptionKind) As String
    Select Case Kind
    Case OptionOut
        ValueDescription = "the file to write"
    Case OptionRoot, OptionLlvm
        ValueDescription = "a folder"
    Case OptionJobs
        ValueDescription = "a number of threads"
    Case OptionTimeLimit
        ValueDescription = "a number of seconds"
    Case OptionMaxErrors
        ValueDescription = "a number of errors"
    End Select
End Function

' Stores the value of an option. Returns False with a message for a number
' that is not a whole number from 1 up.
Private Function TakeValue(ByVal Kind As OptionKind, Argument As String, Value As String, Options As CommandOptions, Message As String) As Boolean
    Dim Number As Long
    Select Case Kind
    Case OptionOut
        Options.OutputPath = Value
    Case OptionRoot
        Options.RootFolder = Value
    Case OptionLlvm
        Options.LlvmFolder = Value
    Case OptionJobs, OptionTimeLimit, OptionMaxErrors
        If Not ReadPositiveNumber(Value, Number) Then
            Message = "the option " & Argument & " needs a whole number from 1 to " & LargestLong & ", not " & Quoted(Value)
            Exit Function
        End If
        Select Case Kind
        Case OptionJobs
            Options.Jobs = Number
        Case OptionTimeLimit
            Options.TimeLimitSeconds = Number
        Case Else
            Options.MaxErrors = Number
        End Select
    End Select
    TakeValue = True
End Function

' Stores an option without a value.
Private Sub TakeSwitch(ByVal Kind As OptionKind, Argument As String, Options As CommandOptions)
    Select Case Kind
    Case OptionOpt
        Select Case AsciiLower(Argument)
        Case "/opt:0"
            Options.Optimisation = OptimiseNone
        Case "/opt:2"
            Options.Optimisation = OptimiseSpeed
        Case Else
            Options.Optimisation = OptimiseSize
        End Select
    Case OptionTimings
        Options.ShowTimings = True
    Case OptionDumpTokens
        Options.DumpTokens = True
    Case OptionDumpSyntax
        Options.DumpSyntax = True
    Case OptionDumpSymbols
        Options.DumpSymbols = True
    Case OptionDumpBound
        Options.DumpBound = True
    Case OptionDumpLowered
        Options.DumpLowered = True
    Case OptionNoCache
        Options.NoCache = True
    End Select
End Sub

' Reads decimal digits as a whole number from 1 to the largest Long.
Private Function ReadPositiveNumber(Text As String, Number As Long) As Boolean
    Dim Position As Long
    Dim Digit As Long
    Dim Value As Long
    If Len(Text) = 0 Then Exit Function
    For Position = 1 To Len(Text)
        ' AscW gives an Integer, negative from U+8000 up; it is stored in a Long
        ' before any arithmetic, which in Integer would overflow for such a
        ' character in VB6.
        Digit = AscW(Mid$(Text, Position, 1))
        If Digit < 48 Or Digit > 57 Then Exit Function
        Digit = Digit - 48
        If Value > (LargestLong - Digit) \ 10 Then Exit Function
        Value = Value * 10 + Digit
    Next
    If Value < 1 Then Exit Function
    Number = Value
    ReadPositiveNumber = True
End Function

' Tells whether the build stops at a dump, before any code is written.
Private Function StopsAtDump(Options As CommandOptions) As Boolean
    StopsAtDump = Options.DumpTokens Or Options.DumpSyntax Or Options.DumpSymbols Or Options.DumpBound Or Options.DumpLowered
End Function

' Checks an output path, as written: it must not be a folder, and the
' compiler never overwrites the executable it runs from. An existing file is
' compared by identity (HostFiles.SameFile), so that another spelling of the
' same file (case, a short 8.3 name, a link) is caught too. Run checks the
' path given with /out; the output a project names for itself goes through
' the same check once the project file is read.
Private Function CheckOutput(OutputPath As String, Message As String) As Boolean
    Dim Output As String
    Dim Running As String
    If Len(OutputPath) = 0 Then
        CheckOutput = True
        Exit Function
    End If
    If Not HostFiles.FullPath(OutputPath, Output, Message) Then Exit Function
    Running = HostFiles.ExecutablePath()
    If AsciiLower(Output) = AsciiLower(Running) Or HostFiles.SameFile(Output, Running) Then
        Message = "the compiler cannot overwrite the executable it runs from: " & OutputPath & vbCrLf & _
            "Build the new compiler into another folder."
        Exit Function
    End If
    If HostFiles.FolderExists(Output) Then
        Message = "the output path is a folder: " & OutputPath
        Exit Function
    End If
    CheckOutput = True
End Function

' Finds the UBE root (Target-Design 5.9): the folder given with /root, which
' must hold std-lib\UBECore.UBE; otherwise the nearest folder holding it,
' from the compiler's own folder up at most three levels, then from the
' current folder up to its volume's root. The message for a root not found
' names every folder tried.
Public Function FindRoot(Given As String, Root As String, Message As String) As Boolean
    Dim Folder As String
    Dim Tried() As String
    Dim TriedCount As Long
    Dim Level As Long
    HostWork.Heartbeat PhaseRootSearch, 0
    If Len(Given) > 0 Then
        If Not HostFiles.FullPath(Given, Folder, Message) Then Exit Function
        If Not HostFiles.FolderExists(Folder) Then
            Message = "the folder given with /root does not exist: " & Given
            Exit Function
        End If
        If Not HostFiles.FileExists(JoinPath(Folder, "std-lib\UBECore.UBE")) Then
            Message = "the folder given with /root is not a UBE root, because it holds no std-lib\UBECore.UBE: " & Folder
            Exit Function
        End If
        Root = Folder
        FindRoot = True
        Exit Function
    End If
    ReDim Tried(0 To 7)
    Folder = ParentFolder(HostFiles.ExecutablePath())
    For Level = 0 To RootLevelsAbove
        If Len(Folder) = 0 Then Exit For
        If TryRoot(Folder, Tried, TriedCount) Then
            Root = Folder
            FindRoot = True
            Exit Function
        End If
        Folder = ParentFolder(Folder)
    Next
    If HostFiles.FullPath(".", Folder, Message) Then
        Do While Len(Folder) > 0
            If TryRoot(Folder, Tried, TriedCount) Then
                Root = Folder
                FindRoot = True
                Exit Function
            End If
            Folder = ParentFolder(Folder)
        Loop
    End If
    If TriedCount = 0 Then
        Tried(0) = "(none: the compiler's own folder could not be read)"
        TriedCount = 1
    End If
    ReDim Preserve Tried(0 To TriedCount - 1)
    Message = "the UBE root was not found: no folder tried holds std-lib\UBECore.UBE. The folders tried:" & vbCrLf & _
        "  " & Join(Tried, vbCrLf & "  ") & vbCrLf & _
        "Give the root with /root <folder>."
End Function

' Tells whether a folder is a UBE root, adding it to the folders tried
' unless it is there already.
Private Function TryRoot(Folder As String, Tried() As String, TriedCount As Long) As Boolean
    Dim Index As Long
    For Index = 0 To TriedCount - 1
        If AsciiLower(Tried(Index)) = AsciiLower(Folder) Then Exit Function
    Next
    If TriedCount > UBound(Tried) Then ReDim Preserve Tried(0 To 2 * TriedCount - 1)
    Tried(TriedCount) = Folder
    TriedCount = TriedCount + 1
    TryRoot = HostFiles.FileExists(JoinPath(Folder, "std-lib\UBECore.UBE"))
End Function

' Finds LLVM (Target-Design 5.9) and checks its major version. The folder
' given with /llvm must hold the tools. Otherwise the first folder holding
' clang.exe among: llvm\bin under the root, LLVM\bin under the 64-bit
' Program Files folder, then each folder of PATH. clang.exe, lld-link.exe
' and llvm-dlltool.exe must all come from that one folder.
Public Function FindLlvm(Given As String, Root As String, Tools As Toolchain, Message As String) As Boolean
    Dim Folder As String
    Dim Candidates() As String
    Dim CandidateCount As Long
    Dim PathFolders() As String
    Dim Index As Long
    Dim Found As Boolean
    HostWork.Heartbeat PhaseLlvmSearch, 0
    If Len(Given) > 0 Then
        If Not HostFiles.FullPath(Given, Folder, Message) Then Exit Function
        If Not HostFiles.FolderExists(Folder) Then
            Message = "the folder given with /llvm does not exist: " & Given
            Exit Function
        End If
        Found = True
    Else
        ReDim Candidates(0 To 7)
        AddCandidate JoinPath(Root, "llvm\bin"), Candidates, CandidateCount
        ' A 32-bit program (the seed) sees the 32-bit Program Files folder
        ' as ProgramFiles; ProgramW6432 names the 64-bit one, where LLVM for
        ' Windows x64 installs.
        AddCandidate ProgramFilesLlvm("ProgramW6432"), Candidates, CandidateCount
        AddCandidate ProgramFilesLlvm("ProgramFiles"), Candidates, CandidateCount
        PathFolders = Split(HostProcess.EnvironmentValue("PATH"), ";")
        For Index = LBound(PathFolders) To UBound(PathFolders)
            AddCandidate Replace(PathFolders(Index), """", ""), Candidates, CandidateCount
        Next
        For Index = 0 To CandidateCount - 1
            If HostFiles.FileExists(JoinPath(Candidates(Index), "clang.exe")) Then
                Folder = Candidates(Index)
                Found = True
                Exit For
            End If
        Next
        If Not Found Then
            If CandidateCount = 0 Then
                Candidates(0) = "(none)"
                CandidateCount = 1
            End If
            ReDim Preserve Candidates(0 To CandidateCount - 1)
            Message = "LLVM was not found: no folder tried holds clang.exe. The folders tried:" & vbCrLf & _
                "  " & Join(Candidates, vbCrLf & "  ") & vbCrLf & _
                "Install LLVM " & TestedLlvmMajor & " for Windows x64, or give its bin folder with /llvm <folder>."
            Exit Function
        End If
    End If
    If Not HostFiles.FullPath(Folder, Tools.LlvmFolder, Message) Then Exit Function
    Tools.ClangPath = JoinPath(Tools.LlvmFolder, "clang.exe")
    Tools.LinkerPath = JoinPath(Tools.LlvmFolder, "lld-link.exe")
    Tools.DllToolPath = JoinPath(Tools.LlvmFolder, "llvm-dlltool.exe")
    Message = MissingTools(Tools)
    If Len(Message) > 0 Then Exit Function
    FindLlvm = CheckClangVersion(Tools, Message)
End Function

' LLVM\bin under the folder an environment variable names, or "" when the
' variable is not set.
Private Function ProgramFilesLlvm(Variable As String) As String
    Dim Folder As String
    Folder = HostProcess.EnvironmentValue(Variable)
    If Len(Folder) > 0 Then ProgramFilesLlvm = JoinPath(Folder, "LLVM\bin")
End Function

' Adds a folder to the LLVM candidates unless it is empty or there already.
Private Sub AddCandidate(Folder As String, Candidates() As String, CandidateCount As Long)
    Dim Index As Long
    Dim Trimmed As String
    Trimmed = Folder
    Do While Len(Trimmed) > 0 And Right$(Trimmed, 1) = " "
        Trimmed = Left$(Trimmed, Len(Trimmed) - 1)
    Loop
    Do While Len(Trimmed) > 0 And Left$(Trimmed, 1) = " "
        Trimmed = Mid$(Trimmed, 2)
    Loop
    If Len(Trimmed) = 0 Then Exit Sub
    For Index = 0 To CandidateCount - 1
        If AsciiLower(Candidates(Index)) = AsciiLower(Trimmed) Then Exit Sub
    Next
    If CandidateCount > UBound(Candidates) Then ReDim Preserve Candidates(0 To 2 * CandidateCount - 1)
    Candidates(CandidateCount) = Trimmed
    CandidateCount = CandidateCount + 1
End Sub

' A message naming the LLVM tools missing from the chosen folder, or "".
Private Function MissingTools(Tools As Toolchain) As String
    Dim Missing() As String
    Dim Count As Long
    ReDim Missing(0 To 2)
    If Not HostFiles.FileExists(Tools.ClangPath) Then
        Missing(Count) = "clang.exe"
        Count = Count + 1
    End If
    If Not HostFiles.FileExists(Tools.LinkerPath) Then
        Missing(Count) = "lld-link.exe"
        Count = Count + 1
    End If
    If Not HostFiles.FileExists(Tools.DllToolPath) Then
        Missing(Count) = "llvm-dlltool.exe"
        Count = Count + 1
    End If
    If Count = 0 Then Exit Function
    ReDim Preserve Missing(0 To Count - 1)
    MissingTools = "the LLVM folder " & Tools.LlvmFolder & " lacks " & Join(Missing, ", ") & "." & vbCrLf & _
        "clang.exe, lld-link.exe and llvm-dlltool.exe must come from one LLVM " & TestedLlvmMajor & " for Windows x64; give its bin folder with /llvm <folder>."
End Function

' Runs "clang --version" and checks that its major version is the one the
' compiler is tested with.
Private Function CheckClangVersion(Tools As Toolchain, Message As String) As Boolean
    Dim Runs(0 To 0) As ToolRun
    Dim Version As String
    Dim Major As Long
    Runs(0).Program = Tools.ClangPath
    ReDim Runs(0).Arguments(0 To 0)
    Runs(0).Arguments(0) = "--version"
    Runs(0).ArgumentCount = 1
    Runs(0).TimeLimitSeconds = VersionTimeLimitSeconds
    If Not HostProcess.StartTool(Runs(0)) Then
        Message = Runs(0).Message
        Exit Function
    End If
    If Not HostProcess.WaitTools(Runs, 0, 0) Then
        Message = Runs(0).Message
        Exit Function
    End If
    If Runs(0).TimedOut Then
        Message = Tools.ClangPath & " --version did not finish within " & VersionTimeLimitSeconds & " seconds and was stopped."
        Exit Function
    End If
    If Runs(0).ExitCode <> 0 Then
        Message = Tools.ClangPath & " --version failed with exit code " & Runs(0).ExitCode & ". It wrote:" & vbCrLf & FirstLines(Runs(0).Output, 5)
        Exit Function
    End If
    If Not ReadClangVersion(Runs(0).Output, Version, Major) Then
        Message = Tools.ClangPath & " did not report a clang version. It wrote:" & vbCrLf & FirstLines(Runs(0).Output, 5)
        Exit Function
    End If
    If Major <> TestedLlvmMajor Then
        Message = "the LLVM in " & Tools.LlvmFolder & " is version " & Version & ", but this compiler is tested with LLVM " & TestedLlvmMajor & "." & vbCrLf & _
            "Install LLVM " & TestedLlvmMajor & " for Windows x64, or give its bin folder with /llvm <folder>."
        Exit Function
    End If
    Tools.ClangVersion = Version
    CheckClangVersion = True
End Function

' Reads the version from clang's "--version" text, whose first line holds
' "clang version 23.1.3" (sometimes after a vendor's name). Returns the
' version as written and its major number.
Private Function ReadClangVersion(Output As String, Version As String, Major As Long) As Boolean
    Dim Position As Long
    Dim Finish As Long
    Dim Character As String
    Dim Value As Long
    Dim Digits As Long
    Dim Code As Long
    Position = InStr(Output, "clang version ")
    If Position = 0 Then Exit Function
    Position = Position + Len("clang version ")
    Finish = Position
    Do While Finish <= Len(Output)
        Character = Mid$(Output, Finish, 1)
        If Character = " " Or Character = vbCr Or Character = vbLf Or Character = vbTab Then Exit Do
        Finish = Finish + 1
    Loop
    Version = Mid$(Output, Position, Finish - Position)
    Do While Digits < Len(Version) And Digits < 9
        ' The code goes into a Long before any arithmetic (see ReadPositiveNumber).
        Code = AscW(Mid$(Version, Digits + 1, 1))
        If Code < 48 Or Code > 57 Then Exit Do
        Value = Value * 10 + (Code - 48)
        Digits = Digits + 1
    Loop
    If Digits = 0 Then Exit Function
    Major = Value
    ReadClangVersion = True
End Function

' The first lines of a tool's output, each indented, for a message.
Private Function FirstLines(Text As String, ByVal Count As Long) As String
    Dim Lines() As String
    Dim Last As Long
    If Len(Text) = 0 Then
        FirstLines = "  (nothing)"
        Exit Function
    End If
    Lines = Split(Replace(Text, vbCr, ""), vbLf)
    Last = UBound(Lines)
    If Last > Count - 1 Then Last = Count - 1
    ReDim Preserve Lines(0 To Last)
    FirstLines = "  " & Join(Lines, vbCrLf & "  ")
End Function

' The folder that holds a file or folder, or "" for a volume's root.
Public Function ParentFolder(Path As String) As String
    Dim Text As String
    Dim Position As Long
    Text = Path
    If Len(Text) > 3 And Right$(Text, 1) = "\" Then Text = Left$(Text, Len(Text) - 1)
    Position = LastSeparator(Text)
    If Position = 0 Then Exit Function
    ' "C:\" is a volume's root and has no parent.
    If Position = Len(Text) Then Exit Function
    ' "\\server\share" is the root of a network volume.
    If Left$(Text, 2) = "\\" And Position <= 2 Then Exit Function
    If Left$(Text, 2) = "\\" And LastSeparator(Left$(Text, Position - 1)) <= 2 Then Exit Function
    If Position = 3 And Mid$(Text, 2, 1) = ":" Then
        ParentFolder = Left$(Text, 3)
    Else
        ParentFolder = Left$(Text, Position - 1)
    End If
End Function

' The position of the last "\" in a path, or 0.
Private Function LastSeparator(Text As String) As Long
    Dim Position As Long
    For Position = Len(Text) To 1 Step -1
        If Mid$(Text, Position, 1) = "\" Then
            LastSeparator = Position
            Exit Function
        End If
    Next
End Function

' A folder and a name joined by one "\".
Public Function JoinPath(Folder As String, Name As String) As String
    If Len(Folder) = 0 Then
        JoinPath = Name
    ElseIf Right$(Folder, 1) = "\" Then
        JoinPath = Folder & Name
    Else
        JoinPath = Folder & "\" & Name
    End If
End Function

' Text with the letters A to Z made lower case and every other character
' kept, so that the result never depends on the machine's language.
Public Function AsciiLower(Text As String) As String
    Dim Result As String
    Dim Position As Long
    Dim Code As Long
    Result = Text
    For Position = 1 To Len(Result)
        Code = AscW(Mid$(Result, Position, 1))
        If Code >= 65 And Code <= 90 Then Mid$(Result, Position, 1) = ChrW$(Code + 32)
    Next
    AsciiLower = Result
End Function

' Text in quotes for a message.
Private Function Quoted(Text As String) As String
    Quoted = """" & Text & """"
End Function
