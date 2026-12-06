Attribute VB_Name = "BootstrapChain"
' The bootstrap chain (Target-Design 5.1-5.3), run when the seed is started
' without a project. The seed builds generation 1 of the compiler from
' compiler\Compiler.UBE, generation 1 builds generation 2 and generation 2
' builds generation 3, each as a child process under a time limit.
' Generations 2 and 3 must be identical, .exe and .pdb, byte for byte; a
' difference between generations 1 and 2 is a warning asking for a bug
' report. Only then is generation 2 copied to bootstrap\bin\UBE.exe.
'
' Everything goes to bootstrap\bin\ of the UBE root: the generations, the
' compiler and bootstrap.log, which holds every command, its output and its
' time. When the root is not found the log goes beside the seed.
Option Explicit

Private Const GenerationCount As Long = 3
' A generation that runs longer than this is stopped and reported.
Private Const GenerationTimeLimitSeconds As Long = 900
Private Const StepLabelWidth As Long = 50

' The log, built in a buffer that doubles, written when the chain ends.
Private LogText As String
Private LogLength As Long
Private LogPath As String
' True once bootstrap\bin\UBE.exe has been replaced in this run.
Private CompilerWritten As Boolean

' Tells whether the arguments ask for the chain: none at all, or only
' /root <folder> and /llvm <folder>. Arguments(0) is the program itself.
Public Function IsChainCommand(Arguments() As String) As Boolean
    Dim Index As Long
    Dim Name As String
    Index = 1
    Do While Index <= UBound(Arguments)
        Name = CompilerCommand.AsciiLower(Arguments(Index))
        If (Name <> "/root" And Name <> "/llvm") Or Index = UBound(Arguments) Then Exit Function
        Index = Index + 2
    Loop
    IsChainCommand = True
End Function

' Runs the chain and returns the exit code: 0 when bootstrap\bin\UBE.exe
' was written, 2 when the chain could not finish.
Public Function RunChain(Arguments() As String) As Long
    Dim GivenRoot As String
    Dim GivenLlvm As String
    Dim Tools As Toolchain
    Dim Message As String
    Dim Bin As String
    Dim Project As String
    Dim Generation As Long
    Dim Builder As String
    Dim Folder As String
    LogText = ""
    LogLength = 0
    CompilerWritten = False
    LogPath = CompilerCommand.JoinPath(CompilerCommand.ParentFolder(HostFiles.ExecutablePath()), "bootstrap.log")
    Say "UBE bootstrap" & vbCrLf
    Note "Seed: " & HostFiles.ExecutablePath()
    If Not ReadChainArguments(Arguments, GivenRoot, GivenLlvm, Message) Then
        RunChain = Fail(Message)
        Exit Function
    End If
    If Not CompilerCommand.FindRoot(GivenRoot, Tools.RootFolder, Message) Then
        RunChain = Fail(Message & vbCrLf & "Put UBE-Bootstrap.exe in bootstrap\bin of the clone, or run it with /root <clone folder>.")
        Exit Function
    End If
    Bin = CompilerCommand.JoinPath(Tools.RootFolder, "bootstrap\bin")
    If Not HostFiles.CreateFolder(Bin, Message) Then
        RunChain = Fail(Message)
        Exit Function
    End If
    LogPath = CompilerCommand.JoinPath(Bin, "bootstrap.log")
    Say "Root:     " & Tools.RootFolder & vbCrLf
    If Not CompilerCommand.FindLlvm(GivenLlvm, Tools.RootFolder, Tools, Message) Then
        RunChain = Fail(Message)
        Exit Function
    End If
    Say "LLVM:     " & Tools.LlvmFolder & " (clang " & Tools.ClangVersion & ")" & vbCrLf
    Project = CompilerCommand.JoinPath(Tools.RootFolder, "compiler\Compiler.UBE")
    If Not HostFiles.FileExists(Project) Then
        RunChain = Fail("compiler\Compiler.UBE is missing in " & Tools.RootFolder & "." & vbCrLf & _
            "It is the compiler's project file and is part of the repository; restore it (git checkout -- compiler/Compiler.UBE) or clone again.")
        Exit Function
    End If
    For Generation = 1 To GenerationCount
        If Generation = 1 Then
            Builder = HostFiles.ExecutablePath()
        Else
            Builder = GenerationFile(Bin, Generation - 1, "UBE.exe")
        End If
        Folder = CompilerCommand.JoinPath(Bin, "generation-" & Generation)
        If Not HostFiles.CreateFolder(Folder, Message) Then
            RunChain = Fail(Message)
            Exit Function
        End If
        If Not BuildGeneration(Generation, Builder, Project, Bin, Tools, Message) Then
            RunChain = Fail(Message)
            Exit Function
        End If
    Next
    If Not CompareGenerations(Bin, 2, 3, True, Message) Then
        RunChain = Fail(Message)
        Exit Function
    End If
    If Not CompareGenerations(Bin, 1, 2, False, Message) Then
        RunChain = Fail(Message)
        Exit Function
    End If
    If Not PublishCompiler(Bin, Message) Then
        RunChain = Fail(Message)
        Exit Function
    End If
    Say "The compiler is bootstrap\bin\UBE.exe" & vbCrLf
    WriteLog
    RunChain = CompilerCommand.ExitBuilt
End Function

' Reads /root and /llvm, each at most once.
Private Function ReadChainArguments(Arguments() As String, GivenRoot As String, GivenLlvm As String, Message As String) As Boolean
    Dim Index As Long
    Dim Name As String
    For Index = 1 To UBound(Arguments) - 1 Step 2
        Name = CompilerCommand.AsciiLower(Arguments(Index))
        If Name = "/root" Then
            If Len(GivenRoot) > 0 Then
                Message = "the option /root is given more than once"
                Exit Function
            End If
            GivenRoot = Arguments(Index + 1)
        Else
            If Len(GivenLlvm) > 0 Then
                Message = "the option /llvm is given more than once"
                Exit Function
            End If
            GivenLlvm = Arguments(Index + 1)
        End If
        If Len(Arguments(Index + 1)) = 0 Then
            Message = "the option " & Arguments(Index) & " needs a folder"
            Exit Function
        End If
    Next
    ReadChainArguments = True
End Function

' Runs one step of the chain: the builder compiles the compiler's project
' into generation-<n>\UBE.exe at optimisation level 2 with the same root and
' LLVM, under the time limit. Prints the step's line and logs everything.
Private Function BuildGeneration(ByVal Generation As Long, Builder As String, Project As String, Bin As String, Tools As Toolchain, Message As String) As Boolean
    Dim Runs(0 To 0) As ToolRun
    Dim Label As String
    Dim Target As String
    Target = GenerationFile(Bin, Generation, "UBE.exe")
    If Generation = 1 Then
        Label = "Step 1 of " & GenerationCount & ": the seed builds generation 1 ..."
    Else
        Label = "Step " & Generation & " of " & GenerationCount & ": generation " & (Generation - 1) & " builds generation " & Generation & " ..."
    End If
    Say Label & Space$(Padding(Label))
    ' Files of an earlier run must not pass for this step's output: a builder
    ' that ended with exit code 0 but wrote nothing would otherwise leave them
    ' to the existence check and the byte comparison.
    If Not HostFiles.DeleteOwnFile(Target, Message) Then
        Say "failed" & vbCrLf
        Exit Function
    End If
    If Not HostFiles.DeleteOwnFile(GenerationFile(Bin, Generation, "UBE.pdb"), Message) Then
        Say "failed" & vbCrLf
        Exit Function
    End If
    Runs(0).Program = Builder
    ReDim Runs(0).Arguments(0 To 7)
    Runs(0).Arguments(0) = Project
    Runs(0).Arguments(1) = "/out"
    Runs(0).Arguments(2) = Target
    Runs(0).Arguments(3) = "/opt:2"
    Runs(0).Arguments(4) = "/root"
    Runs(0).Arguments(5) = Tools.RootFolder
    Runs(0).Arguments(6) = "/llvm"
    Runs(0).Arguments(7) = Tools.LlvmFolder
    Runs(0).ArgumentCount = 8
    Runs(0).Folder = Bin
    Runs(0).TimeLimitSeconds = GenerationTimeLimitSeconds
    Note "Command: " & Builder & " " & Project & " /out " & Target & " /opt:2 /root " & Tools.RootFolder & " /llvm " & Tools.LlvmFolder
    If Not HostProcess.StartTool(Runs(0)) Then
        Say "failed" & vbCrLf
        Message = Runs(0).Message
        Exit Function
    End If
    If Not HostProcess.WaitTools(Runs, 0, 0) Then
        Say "failed" & vbCrLf
        Message = Runs(0).Message
        Exit Function
    End If
    Note "Output:" & vbCrLf & Runs(0).Output
    Note "Exit code " & Runs(0).ExitCode & ", " & Runs(0).Milliseconds & " ms"
    If Len(Runs(0).Warning) > 0 Then Note "Warning: " & Runs(0).Warning
    If Runs(0).TimedOut Then
        Say "stopped" & vbCrLf
        Message = "generation " & Generation & " was not built within " & GenerationTimeLimitSeconds & " seconds and was stopped; the compiler that built it may hang."
        Exit Function
    End If
    If Runs(0).ExitCode <> 0 Then
        Say "failed" & vbCrLf
        Message = "building generation " & Generation & " failed with exit code " & Runs(0).ExitCode & ". The compiler wrote:" & vbCrLf & Indent(Runs(0).Output)
        Exit Function
    End If
    If Not HostFiles.FileExists(Target) Or Not HostFiles.FileExists(GenerationFile(Bin, Generation, "UBE.pdb")) Then
        Say "failed" & vbCrLf
        Message = "building generation " & Generation & " reported success but did not write UBE.exe and UBE.pdb in " & CompilerCommand.ParentFolder(Target)
        Exit Function
    End If
    Say "ok " & Right$("    " & (Runs(0).Milliseconds \ 1000), 4) & " s" & vbCrLf
    BuildGeneration = True
End Function

' Compares two generations' UBE.exe and UBE.pdb byte for byte and prints
' the check's line. A difference fails the chain when Required is True and
' is otherwise a warning.
Private Function CompareGenerations(Bin As String, ByVal First As Long, ByVal Second As Long, ByVal Required As Boolean, Message As String) As Boolean
    Dim Label As String
    Dim Same As Boolean
    Dim Difference As String
    Label = "Check: generation " & First & " and generation " & Second & " are identical ..."
    Say Label & " "
    If Not SameFiles(GenerationFile(Bin, First, "UBE.exe"), GenerationFile(Bin, Second, "UBE.exe"), Same, Difference, Message) Then
        Say "failed" & vbCrLf
        Exit Function
    End If
    If Same Then
        If Not SameFiles(GenerationFile(Bin, First, "UBE.pdb"), GenerationFile(Bin, Second, "UBE.pdb"), Same, Difference, Message) Then
            Say "failed" & vbCrLf
            Exit Function
        End If
    End If
    If Same Then
        Say "ok" & vbCrLf
    ElseIf Required Then
        Say "differ" & vbCrLf
        Message = "generations " & First & " and " & Second & " differ: " & Difference & vbCrLf & _
            "The compiler does not build itself to the same bytes twice. This is a bug in UBE; please report it with bootstrap\bin\bootstrap.log."
        Exit Function
    Else
        Say "differ (warning)" & vbCrLf
        Say "Warning: " & Difference & ". The compiler built by VB6 and the compiler built by UBE" & vbCrLf & _
            "do not produce the same bytes. The compiler is usable, but this is a bug in UBE;" & vbCrLf & _
            "please report it with bootstrap\bin\bootstrap.log." & vbCrLf
    End If
    CompareGenerations = True
End Function

' Compares two files byte for byte. Returns False when one cannot be read;
' otherwise Same tells the result and Difference where the files differ.
Private Function SameFiles(FirstPath As String, SecondPath As String, Same As Boolean, Difference As String, Message As String) As Boolean
    Dim FirstBytes() As Byte
    Dim SecondBytes() As Byte
    Dim FirstCount As Long
    Dim SecondCount As Long
    Dim Index As Long
    If Not HostFiles.ReadAllBytes(FirstPath, FirstBytes, FirstCount, Message) Then Exit Function
    If Not HostFiles.ReadAllBytes(SecondPath, SecondBytes, SecondCount, Message) Then Exit Function
    Same = False
    If FirstCount <> SecondCount Then
        Difference = FirstPath & " has " & FirstCount & " bytes and " & SecondPath & " has " & SecondCount
    Else
        For Index = 0 To FirstCount - 1
            If FirstBytes(Index) <> SecondBytes(Index) Then Exit For
        Next
        If Index >= FirstCount Then
            Same = True
        Else
            Difference = FirstPath & " and " & SecondPath & " differ first at byte " & Index
        End If
    End If
    Note "Compared " & FirstPath & " with " & SecondPath & ": " & IIf(Same, "identical", Difference)
    SameFiles = True
End Function

' Copies generation 2 to bootstrap\bin\UBE.exe and UBE.pdb. Both are written
' beside their targets as .partial files first, so that a failed copy (a full
' disk, a lock) leaves the earlier compiler as it was. Then UBE.exe is moved
' into place, then UBE.pdb. Should the move of UBE.exe fail (the compiler is
' running), nothing has changed. Should only the move of UBE.pdb fail, the
' old UBE.pdb is deleted, so that no .pdb of another build stays beside the
' new UBE.exe, and the message says so.
Private Function PublishCompiler(Bin As String, Message As String) As Boolean
    Dim Compiler As String
    Dim Symbols As String
    Dim Ignored As String
    Compiler = CompilerCommand.JoinPath(Bin, "UBE.exe")
    Symbols = CompilerCommand.JoinPath(Bin, "UBE.pdb")
    If Not CopyFile(GenerationFile(Bin, 2, "UBE.exe"), Compiler & ".partial", Message) Then
        HostFiles.DeleteOwnFile Compiler & ".partial", Ignored
        Exit Function
    End If
    If Not CopyFile(GenerationFile(Bin, 2, "UBE.pdb"), Symbols & ".partial", Message) Then
        HostFiles.DeleteOwnFile Compiler & ".partial", Ignored
        HostFiles.DeleteOwnFile Symbols & ".partial", Ignored
        Exit Function
    End If
    If Not HostFiles.MoveReplacing(Compiler & ".partial", Compiler, Message) Then
        HostFiles.DeleteOwnFile Compiler & ".partial", Ignored
        HostFiles.DeleteOwnFile Symbols & ".partial", Ignored
        Message = Message & vbCrLf & "Close every program that runs bootstrap\bin\UBE.exe and run the bootstrap again."
        Exit Function
    End If
    CompilerWritten = True
    If Not HostFiles.MoveReplacing(Symbols & ".partial", Symbols, Message) Then
        HostFiles.DeleteOwnFile Symbols & ".partial", Ignored
        HostFiles.DeleteOwnFile Symbols, Ignored
        Message = Message & vbCrLf & "bootstrap\bin\UBE.exe was written, but its UBE.pdb was not; debugging the compiler needs a new run."
        Exit Function
    End If
    Note "Moved the copies into place as " & Compiler & " and " & Symbols
    PublishCompiler = True
End Function

' Called by HostEntry after an internal compiler error while the chain ran:
' adds the error to the log, writes the log and says where it is. Before the
' chain has named its log there is none to write. Errors here are ignored by
' the caller.
Public Sub WriteLogAfterError(ByVal Number As Long, Description As String)
    If Len(LogPath) = 0 Then Exit Sub
    Note "Internal compiler error: error " & Number & " (" & Description & ")"
    If WriteLog() Then HostConsole.WriteError "The log is " & LogPath & vbCrLf
End Sub

' Copies a file by replacing the target as a whole.
Private Function CopyFile(Source As String, Target As String, Message As String) As Boolean
    Dim Bytes() As Byte
    Dim Count As Long
    If Not HostFiles.ReadAllBytes(Source, Bytes, Count, Message) Then Exit Function
    If Not HostFiles.ReplaceFile(Target, Bytes, Count, Message) Then Exit Function
    Note "Copied " & Source & " to " & Target
    CopyFile = True
End Function

' A file of a generation's folder.
Private Function GenerationFile(Bin As String, ByVal Generation As Long, Name As String) As String
    GenerationFile = CompilerCommand.JoinPath(Bin, "generation-" & Generation & "\" & Name)
End Function

' Spaces that line up the results of the steps.
Private Function Padding(Label As String) As Long
    If Len(Label) < StepLabelWidth Then Padding = StepLabelWidth - Len(Label) Else Padding = 1
End Function

' Ends the chain after a failure: prints what failed, where the log is and
' what to do, writes the log and returns exit code 2.
Private Function Fail(Message As String) As Long
    HostConsole.WriteError "error: " & Message & vbCrLf
    Note "Error: " & Message
    If WriteLog() Then
        HostConsole.WriteError "The log is " & LogPath & vbCrLf
    End If
    If CompilerWritten Then
        HostConsole.WriteError "Fix the cause named above and run UBE-Bootstrap.exe again." & vbCrLf
    Else
        HostConsole.WriteError "Fix the cause named above and run UBE-Bootstrap.exe again. Nothing was written to bootstrap\bin\UBE.exe." & vbCrLf
    End If
    Fail = CompilerCommand.ExitCouldNotRun
End Function

' Prints text and adds it to the log.
Private Sub Say(Text As String)
    HostConsole.WriteOut Text
    AppendLog Text
End Sub

' Adds a line to the log only.
Private Sub Note(Text As String)
    If LogLength > 0 Then
        If Mid$(LogText, LogLength, 1) <> vbLf Then AppendLog vbCrLf
    End If
    AppendLog Text & vbCrLf
End Sub

' Appends text to the log buffer, doubling it when it is full; text built
' with & in a loop takes time that grows with the square of its length.
Private Sub AppendLog(Text As String)
    Dim Needed As Long
    Needed = LogLength + Len(Text)
    If Needed > Len(LogText) Then
        If Needed < 2 * Len(LogText) Then
            LogText = LogText & Space$(Len(LogText))
        Else
            LogText = LogText & Space$(Needed)
        End If
    End If
    Mid$(LogText, LogLength + 1, Len(Text)) = Text
    LogLength = Needed
End Sub

' Writes the log as UTF-8. Returns False, after saying so, when it cannot.
Private Function WriteLog() As Boolean
    Dim Bytes() As Byte
    Dim Count As Long
    Dim Message As String
    HostText.EncodeUtf8 Left$(LogText, LogLength), Bytes, Count
    If Not HostFiles.ReplaceFile(LogPath, Bytes, Count, Message) Then
        HostConsole.WriteError "The log could not be written: " & Message & vbCrLf
        Exit Function
    End If
    WriteLog = True
End Function

' Text with every line indented, for a tool's output in a message.
Private Function Indent(Text As String) As String
    Dim Lines As String
    Lines = Replace(Text, vbCrLf, vbLf)
    Do While Right$(Lines, 1) = vbLf
        Lines = Left$(Lines, Len(Lines) - 1)
    Loop
    If Len(Lines) = 0 Then
        Indent = "  (nothing)"
    Else
        Indent = "  " & Replace(Lines, vbLf, vbCrLf & "  ")
    End If
End Function
