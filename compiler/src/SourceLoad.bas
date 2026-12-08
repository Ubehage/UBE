Attribute VB_Name = "SourceLoad"
' P0, Load (Target-Design 6.2, 5.9, 5.10): reads the project file and the
' standard library's std-lib\UBECore.UBE, checks them, resolves and
' de-duplicates the source paths, and reads every source file's bytes, one
' work item per file (CompilerWork.DoWork). It keeps the table of the
' build's files, which later passes and the diagnostics use: the project
' files first, then the modules, the project's in the order of its Source
' lines and then the library's.
'
' A relative Source path is relative to the folder of the project file that
' lists it; an absolute one is accepted. A file is identified by its full
' path (compared without regard to ASCII case): listed twice by one project
' file it is an error, listed by the project and by the library it is one
' module. Messages show the path as written; a library file as std-lib\
' and the path as written in UBECore.UBE.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

Public Enum LoadOutcome
    LoadSucceeded = 0
    LoadFoundErrors = 1
    LoadCouldNotRun = 2
End Enum

Public Enum BuildFileKind
    FileKindProject = 1
    FileKindModule = 2
End Enum

' One file of the build.
Public Type BuildFile
    Shown As String                 ' the path as messages show it
    FullPath As String
    Kind As Long                    ' a BuildFileKind
    InLibrary As Boolean
    ListedIn As Long                ' a module: the project file that lists it
    ListedStart As Long             ' and where its Source value stands there
    ListedLength As Long
    Bytes() As Byte
    ByteCount As Long
    ReadFailed As Boolean           ' set by the work item that reads it
    ReadMessage As String
    Text As String                  ' a project file's text (source files: P1)
    LineStarts() As Long
    LineCount As Long
    CodePage As Long                ' a module: its project's CodePage key, or 0
    Encoding As Long                ' a module after P1: an EncodingKind
    EncodingPage As Long            ' and the code page it was read in
End Type

' How P1 chose a module's encoding (Target-Design 6.3).
Public Enum EncodingKind
    EncodingUtf8Mark = 1            ' a UTF-8 byte-order mark
    EncodingDeclared = 2            ' the project's CodePage key
    EncodingUtf8 = 3                ' no mark, no key, and valid UTF-8
    EncodingSystem = 4              ' the system's ANSI code page
End Enum

' The system's code page, read once before P1's job.
Private SystemPage As Long

Private Const LibraryProject As String = "std-lib\UBECore.UBE"
Private Const LibraryShownFolder As String = "std-lib\"

Private Files() As BuildFile
Private FileTotal As Long
' The modules are Files(FirstModule) to Files(FileTotal - 1).
Private FirstModule As Long

' The full paths of the modules in ASCII lower case, sorted, each with the
' project file that lists it, for finding a file listed twice.
Private Keys() As String
Private KeyOwners() As Long
Private KeyTotal As Long

' Loads the build: ProjectShown is the project path as written, ProjectFull
' its full path, Root the UBE root. A Library project is accepted only when
' AllowLibrary is set (a /dump build). Returns LoadCouldNotRun with Message
' when a project file cannot be read; LoadFoundErrors when it added
' diagnostics.
Public Function LoadBuild(ProjectShown As String, ProjectFull As String, Root As String, ByVal AllowLibrary As Boolean, Message As String) As Long
    Dim Project As ProjectInfo
    Dim Library As ProjectInfo
    Dim ProjectIndex As Long
    Dim LibraryIndex As Long
    Dim LibraryFull As String
    Dim ProjectRead As Boolean
    Dim LibraryRead As Boolean
    Dim IsLibraryItself As Boolean
    HostWork.Heartbeat PhaseLoad, 0
    Diagnostics.ClearDiagnostics
    Erase Files
    FileTotal = 0
    Erase Keys
    Erase KeyOwners
    KeyTotal = 0
    ReDim Files(0 To 15)
    ProjectIndex = AddFile(ProjectShown, ProjectFull, FileKindProject, False)
    If Not ReadProjectFile(ProjectIndex, Message) Then
        LoadBuild = LoadCouldNotRun
        Exit Function
    End If
    ProjectRead = ReadIfText(ProjectIndex, Project)
    LibraryFull = CompilerCommand.JoinPath(Root, LibraryProject)
    IsLibraryItself = (AsciiLower(LibraryFull) = AsciiLower(ProjectFull))
    If Not IsLibraryItself Then IsLibraryItself = HostFiles.SameFile(LibraryFull, ProjectFull)
    LibraryIndex = -1
    If Not IsLibraryItself Then
        LibraryIndex = AddFile(LibraryProject, LibraryFull, FileKindProject, True)
        If Not ReadProjectFile(LibraryIndex, Message) Then
            Message = "the standard library's project could not be read: " & Message
            LoadBuild = LoadCouldNotRun
            Exit Function
        End If
        LibraryRead = ReadIfText(LibraryIndex, Library)
        If LibraryRead Then CheckLibrary Library
    End If
    If ProjectRead And Project.Kind = ProjectKindLibrary And Not AllowLibrary Then
        Diagnostics.AddError CodeProjectLibraryBuilt, ProjectIndex, Project.KindStart, Project.KindLength
    End If
    If Diagnostics.ErrorCount() > 0 Then
        LoadBuild = LoadFoundErrors
        Exit Function
    End If
    Directives.PrepareConstants Project, Library, (LibraryIndex >= 0)
    FirstModule = FileTotal
    AddModules Project, ProjectFull, ""
    If LibraryIndex >= 0 Then AddModules Library, LibraryFull, LibraryShownFolder
    If Not HostWork.RunWork(JobLoadFiles, FileTotal - FirstModule) Then
        Message = "the build was cancelled"
        LoadBuild = LoadCouldNotRun
        Exit Function
    End If
    ReportUnreadable
    If Not HostWork.PhaseSucceeded(PhaseLoad) Then
        Message = "the load phase did not succeed"
        LoadBuild = LoadCouldNotRun
        Exit Function
    End If
    If Diagnostics.ErrorCount() > 0 Then LoadBuild = LoadFoundErrors
End Function

' Reads one module's bytes: work item Index of the job JobLoadFiles. It
' writes only its own file's slot.
Public Sub LoadModuleBytes(ByVal Index As Long)
    Dim Slot As Long
    Dim Message As String
    HostWork.Heartbeat PhaseLoad, Index + 1
    Slot = FirstModule + Index
    If HostFiles.ReadAllBytes(Files(Slot).FullPath, Files(Slot).Bytes, Files(Slot).ByteCount, Message) Then
        Files(Slot).ReadFailed = False
    Else
        Files(Slot).ReadFailed = True
        Files(Slot).ReadMessage = Message
    End If
End Sub

' P1, Decode, and P3, Scan (Target-Design 6.2, 6.3): every module's bytes to
' text with its line table, then its tokens, each one work item per module.
' Returns False with Message when the build was cancelled; faults the
' scanner found are diagnostics.
Public Function DecodeAndScan(Message As String) As Boolean
    HostWork.Heartbeat PhaseDecode, 0
    SystemPage = HostText.SystemCodePage()
    If Not HostWork.RunWork(JobDecodeFiles, FileTotal - FirstModule) Then
        Message = "the build was cancelled"
        Exit Function
    End If
    If Not HostWork.PhaseSucceeded(PhaseDecode) Then
        Message = "the decode phase did not succeed"
        Exit Function
    End If
    HostWork.Heartbeat PhaseScan, 0
    SourceScan.PrepareScan FileTotal
    Directives.PrepareDirectives FileTotal
    If Not HostWork.RunWork(JobScanFiles, FileTotal - FirstModule) Then
        Message = "the build was cancelled"
        Exit Function
    End If
    SourceScan.ReportScanProblems
    Directives.ReportDirectiveProblems
    If Not HostWork.PhaseSucceeded(PhaseScan) Then
        Message = "the scan phase did not succeed"
        Exit Function
    End If
    DecodeAndScan = True
End Function

' P1 for one module: work item Index of the job JobDecodeFiles. A UTF-8 mark
' means UTF-8; otherwise the project's CodePage; otherwise UTF-8 when the
' bytes are valid UTF-8; otherwise the system's code page. UTF-8 is decoded
' in shared source, other code pages by the host. The bytes are dropped once
' the file is text.
Public Sub DecodeModule(ByVal Index As Long)
    Dim Slot As Long
    Dim Count As Long
    HostWork.Heartbeat PhaseDecode, Index + 1
    Slot = FirstModule + Index
    Count = Files(Slot).ByteCount
    If TextDecode.HasUtf8Mark(Files(Slot).Bytes, 0, Count) Then
        Files(Slot).Encoding = EncodingUtf8Mark
        Files(Slot).EncodingPage = TextDecode.CodePageUtf8
        Files(Slot).Text = TextDecode.Utf8ToText(Files(Slot).Bytes, 3, Count - 3)
    ElseIf Files(Slot).CodePage <> 0 Then
        Files(Slot).Encoding = EncodingDeclared
        Files(Slot).EncodingPage = Files(Slot).CodePage
        Files(Slot).Text = DecodeIn(Slot, Files(Slot).CodePage)
    ElseIf TextDecode.IsValidUtf8(Files(Slot).Bytes, 0, Count) Then
        Files(Slot).Encoding = EncodingUtf8
        Files(Slot).EncodingPage = TextDecode.CodePageUtf8
        Files(Slot).Text = TextDecode.Utf8ToText(Files(Slot).Bytes, 0, Count)
    Else
        Files(Slot).Encoding = EncodingSystem
        Files(Slot).EncodingPage = SystemPage
        Files(Slot).Text = DecodeIn(Slot, SystemPage)
    End If
    Files(Slot).LineCount = TextDecode.FindLineStarts(Files(Slot).Text, Files(Slot).LineStarts)
    Erase Files(Slot).Bytes
    Files(Slot).ByteCount = 0
End Sub

' P4, Parse (Target-Design 6.2, 6.4): every module's syntax tree, one work
' item per module. Returns False with Message when the build was cancelled;
' faults the parser found are diagnostics.
Public Function ParseModules(Message As String) As Boolean
    HostWork.Heartbeat PhaseParse, 0
    ParseDeclarations.PrepareParse FileTotal
    If Not HostWork.RunWork(JobParseFiles, FileTotal - FirstModule) Then
        Message = "the build was cancelled"
        Exit Function
    End If
    ParseDeclarations.ReportParseProblems
    If Not HostWork.PhaseSucceeded(PhaseParse) Then
        Message = "the parse phase did not succeed"
        Exit Function
    End If
    ParseModules = True
End Function

' P4 for one module: work item Index of the job JobParseFiles.
Public Sub ParseModule(ByVal Index As Long)
    HostWork.Heartbeat PhaseParse, Index + 1
    ParseDeclarations.ParseFile FirstModule + Index
End Sub

' P5, Collect (Target-Design 6.2, 6.6): every module's names and symbols, one
' work item per module. Returns False with Message when the build was
' cancelled; names declared twice are diagnostics.
Public Function CollectModules(Message As String) As Boolean
    HostWork.Heartbeat PhaseCollect, 0
    SymbolCollect.PrepareCollect FileTotal
    If Not HostWork.RunWork(JobCollectFiles, FileTotal - FirstModule) Then
        Message = "the build was cancelled"
        Exit Function
    End If
    SymbolCollect.ReportCollectProblems
    If Not HostWork.PhaseSucceeded(PhaseCollect) Then
        Message = "the collect phase did not succeed"
        Exit Function
    End If
    CollectModules = True
End Function

' P6, Declare (Target-Design 6.2, 6.5-6.7, 6.10): after P5's barrier, on one
' thread, the build's tables, every declaration's type, the declared values and
' the layouts (Declarations). Returns False with Message when the phase did not
' succeed; errors in the declarations are diagnostics.
Public Function DeclareModules(Message As String) As Boolean
    HostWork.Heartbeat PhaseDeclare, 0
    Declarations.DeclareBuild
    If Not HostWork.PhaseSucceeded(PhaseDeclare) Then
        Message = "the declare phase did not succeed"
        Exit Function
    End If
    DeclareModules = True
End Function

' P7, Bind (Target-Design 6.2, 6.11): after P6's barrier, the bound tree of
' every procedure with a body, one work item per procedure. Returns False with
' Message when the build was cancelled; faults are diagnostics.
Public Function BindProcedures(Message As String) As Boolean
    Dim Count As Long
    HostWork.Heartbeat PhaseBind, 0
    Count = BindCore.PrepareBind()
    If Not HostWork.RunWork(JobBindProcedures, Count) Then
        Message = "the build was cancelled"
        Exit Function
    End If
    BindCore.ReportBindProblems
    If Not HostWork.PhaseSucceeded(PhaseBind) Then
        Message = "the bind phase did not succeed"
        Exit Function
    End If
    BindProcedures = True
End Function

' P7 for one procedure: work item Index of the job JobBindProcedures.
Public Sub BindProcedure(ByVal Index As Long)
    HostWork.Heartbeat PhaseBind, Index + 1
    BindCore.BindItem Index
End Sub

' P5 for one module: work item Index of the job JobCollectFiles.
Public Sub CollectModule(ByVal Index As Long)
    HostWork.Heartbeat PhaseCollect, Index + 1
    SymbolCollect.CollectFile FirstModule + Index
End Sub

' P3 and P2 for one module: work item Index of the job JobScanFiles. The tokens,
' then which lines are live (Directives).
Public Sub ScanModule(ByVal Index As Long)
    Dim Slot As Long
    HostWork.Heartbeat PhaseScan, Index + 1
    Slot = FirstModule + Index
    SourceScan.ScanText Files(Slot).Text, Files(Slot).LineStarts, Files(Slot).LineCount, Slot
    Directives.ApplyDirectives Slot, Files(Slot).Text, Files(Slot).InLibrary
End Sub

' A module's bytes as text in a code page: UTF-8 in shared source, any other
' through the host.
Private Function DecodeIn(ByVal Slot As Long, ByVal CodePage As Long) As String
    If CodePage = TextDecode.CodePageUtf8 Then
        DecodeIn = TextDecode.Utf8ToText(Files(Slot).Bytes, 0, Files(Slot).ByteCount)
    Else
        DecodeIn = HostText.DecodeBytes(Files(Slot).Bytes, 0, Files(Slot).ByteCount, CodePage)
    End If
End Function

' The index of the first module; modules follow the project files.
Public Function FirstModuleIndex() As Long
    FirstModuleIndex = FirstModule
End Function

' Tells whether a module comes from the library.
Public Function FileInLibrary(ByVal File As Long) As Boolean
    If File >= 0 And File < FileTotal Then FileInLibrary = Files(File).InLibrary
End Function

' A file's text (a copy, for dumps).
Public Function FileText(ByVal File As Long) As String
    If File >= 0 And File < FileTotal Then FileText = Files(File).Text
End Function

' How P1 read a module, for dumps: "UTF-8 with a mark", "UTF-8", "code page
' n (declared)" or "code page n (system)".
Public Function FileEncodingName(ByVal File As Long) As String
    Select Case Files(File).Encoding
    Case EncodingUtf8Mark
        FileEncodingName = "UTF-8 with a mark"
    Case EncodingDeclared
        FileEncodingName = "code page " & Files(File).EncodingPage & " (declared)"
    Case EncodingUtf8
        FileEncodingName = "UTF-8"
    Case EncodingSystem
        FileEncodingName = "code page " & Files(File).EncodingPage & " (system)"
    End Select
End Function

' The count of files in the build: project files and modules.
Public Function FileCount() As Long
    FileCount = FileTotal
End Function

' The count of modules, of the project (InLibrary False) or of the library.
Public Function ModuleCount(ByVal InLibrary As Boolean) As Long
    Dim Index As Long
    Dim Count As Long
    For Index = FirstModule To FileTotal - 1
        If Files(Index).InLibrary = InLibrary Then Count = Count + 1
    Next
    ModuleCount = Count
End Function

' A file's path as messages show it.
Public Function FileShownPath(ByVal File As Long) As String
    If File >= 0 And File < FileTotal Then FileShownPath = Files(File).Shown
End Function

' The line and column of an offset in a file's text; line 1 and the offset
' plus 1 while the file has no line table.
Public Sub FilePosition(ByVal File As Long, ByVal Offset As Long, Line As Long, Column As Long)
    If File >= 0 And File < FileTotal Then
        If Files(File).LineCount > 0 Then
            TextDecode.LineAndColumn Files(File).LineStarts, Files(File).LineCount, Offset, Line, Column
            Exit Sub
        End If
    End If
    Line = 1
    Column = Offset + 1
End Sub

' Adds a file to the table and returns its index.
Private Function AddFile(Shown As String, FullPath As String, ByVal Kind As Long, ByVal InLibrary As Boolean) As Long
    If FileTotal > UBound(Files) Then ReDim Preserve Files(0 To 2 * FileTotal - 1)
    Files(FileTotal).Shown = Shown
    Files(FileTotal).FullPath = FullPath
    Files(FileTotal).Kind = Kind
    Files(FileTotal).InLibrary = InLibrary
    Files(FileTotal).ListedIn = -1
    Files(FileTotal).ByteCount = 0
    Files(FileTotal).ReadFailed = False
    Files(FileTotal).ReadMessage = ""
    Files(FileTotal).Text = ""
    Files(FileTotal).LineCount = 0
    AddFile = FileTotal
    FileTotal = FileTotal + 1
End Function

' Reads a project file's bytes and, when they are valid UTF-8, its text and
' line table. Returns False with Message only when the file cannot be read;
' text that is not UTF-8 is a diagnostic.
Private Function ReadProjectFile(ByVal File As Long, Message As String) As Boolean
    Dim First As Long
    If Not HostFiles.ReadAllBytes(Files(File).FullPath, Files(File).Bytes, Files(File).ByteCount, Message) Then Exit Function
    ReadProjectFile = True
    If Files(File).ByteCount = 0 Then
        Files(File).LineCount = TextDecode.FindLineStarts(Files(File).Text, Files(File).LineStarts)
        Exit Function
    End If
    If TextDecode.HasUtf8Mark(Files(File).Bytes, 0, Files(File).ByteCount) Then First = 3
    If Not TextDecode.IsValidUtf8(Files(File).Bytes, First, Files(File).ByteCount - First) Then
        Diagnostics.AddError CodeProjectText, File, 0, 0, "A project file must be UTF-8 text, and this one is not"
        Files(File).ReadFailed = True
        Exit Function
    End If
    Files(File).Text = HostText.DecodeBytes(Files(File).Bytes, First, Files(File).ByteCount - First, TextDecode.CodePageUtf8)
    Files(File).LineCount = TextDecode.FindLineStarts(Files(File).Text, Files(File).LineStarts)
End Function

' Reads a project file's text into Info unless its bytes were not UTF-8.
' Returns True when it was read without a diagnostic.
Private Function ReadIfText(ByVal File As Long, Info As ProjectInfo) As Boolean
    If Files(File).ReadFailed Then Exit Function
    ReadIfText = ProjectFile.ReadProjectText(File, Files(File).Text, Info)
End Function

' Checks that the library's project is a Library named UBECore.
Private Sub CheckLibrary(Library As ProjectInfo)
    If Library.Kind <> ProjectKindLibrary Then
        Diagnostics.AddError CodeProjectNotLibrary, Library.File, Library.KindStart, Library.KindLength, "its Kind is not Library"
    ElseIf AsciiLower(Library.Name) <> "ubecore" Then
        Diagnostics.AddError CodeProjectNotLibrary, Library.File, Library.NameStart, Library.NameLength, "its Name is not UBECore"
    End If
End Sub

' Adds the modules a project file lists, resolving each path against the
' folder of the project file. A file already listed by another project file
' is one module; a file listed twice by this one is an error.
Private Sub AddModules(Info As ProjectInfo, ProjectFull As String, ShownPrefix As String)
    Dim Index As Long
    Dim Written As String
    Dim Joined As String
    Dim Full As String
    Dim Message As String
    Dim Owner As Long
    Dim ModuleIndex As Long
    For Index = 0 To Info.SourceCount - 1
        Written = Info.Sources(Index).Written
        Joined = Replace(Written, "/", "\")
        If Not IsAbsolutePath(Joined) Then Joined = CompilerCommand.JoinPath(CompilerCommand.ParentFolder(ProjectFull), Joined)
        If Not HostFiles.FullPath(Joined, Full, Message) Then
            Diagnostics.AddError CodeProjectSourceUnreadable, Info.File, Info.Sources(Index).Start, Info.Sources(Index).Length, Written, Message
        Else
            Owner = FindOrAddKey(AsciiLower(Full), Info.File)
            If Owner = Info.File Then
                Diagnostics.AddError CodeProjectSourceTwice, Info.File, Info.Sources(Index).Start, Info.Sources(Index).Length, Written
            ElseIf Owner < 0 Then
                ModuleIndex = AddFile(ShownPrefix & Written, Full, FileKindModule, Len(ShownPrefix) > 0)
                Files(ModuleIndex).ListedIn = Info.File
                Files(ModuleIndex).CodePage = Info.CodePage
                Files(ModuleIndex).ListedStart = Info.Sources(Index).Start
                Files(ModuleIndex).ListedLength = Info.Sources(Index).Length
            End If
        End If
    Next
End Sub

' Tells whether a path (with \ as separator) is absolute: it starts with \
' or with a drive letter and a colon.
Private Function IsAbsolutePath(Path As String) As Boolean
    If Left$(Path, 1) = "\" Then
        IsAbsolutePath = True
    ElseIf Mid$(Path, 2, 1) = ":" Then
        IsAbsolutePath = True
    End If
End Function

' Looks a module's key up. Returns the project file that listed it first,
' or -1 after adding it for Owner.
Private Function FindOrAddKey(Key As String, ByVal Owner As Long) As Long
    Dim Low As Long
    Dim High As Long
    Dim Middle As Long
    Dim Order As Long
    Dim Index As Long
    If KeyTotal = 0 Then
        ReDim Keys(0 To 15)
        ReDim KeyOwners(0 To 15)
    End If
    ' The first position whose key is not below Key.
    Low = 0
    High = KeyTotal
    Do While Low < High
        Middle = (Low + High) \ 2
        If StrComp(Keys(Middle), Key, vbBinaryCompare) < 0 Then
            Low = Middle + 1
        Else
            High = Middle
        End If
    Loop
    If Low < KeyTotal Then
        Order = StrComp(Keys(Low), Key, vbBinaryCompare)
        If Order = 0 Then
            FindOrAddKey = KeyOwners(Low)
            Exit Function
        End If
    End If
    If KeyTotal > UBound(Keys) Then
        ReDim Preserve Keys(0 To 2 * KeyTotal - 1)
        ReDim Preserve KeyOwners(0 To 2 * KeyTotal - 1)
    End If
    For Index = KeyTotal To Low + 1 Step -1
        Keys(Index) = Keys(Index - 1)
        KeyOwners(Index) = KeyOwners(Index - 1)
    Next
    Keys(Low) = Key
    KeyOwners(Low) = Owner
    KeyTotal = KeyTotal + 1
    FindOrAddKey = -1
End Function

' Reports each module whose bytes could not be read, at its Source line.
Private Sub ReportUnreadable()
    Dim Index As Long
    For Index = FirstModule To FileTotal - 1
        If Files(Index).ReadFailed Then
            Diagnostics.AddError CodeProjectSourceUnreadable, Files(Index).ListedIn, Files(Index).ListedStart, Files(Index).ListedLength, Files(Index).Shown, Files(Index).ReadMessage
        End If
    Next
End Sub
