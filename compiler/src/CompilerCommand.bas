Attribute VB_Name = "CompilerCommand"
' The compiler's command:
'   UBE <project.UBE> [/out <program.exe>] [/root <folder>] [/llvm <folder>]
' Exit codes (decision 9): 0 built, 1 errors in the program, 2 the build
' could not run, 3 internal compiler error (given by the host).
Option Explicit

Public Const ExitBuilt As Long = 0&
Public Const ExitProgramErrors As Long = 1&
Public Const ExitCannotBuild As Long = 2&
Public Const ExitInternalError As Long = 3&

Private Const CodeMain As Long = 4003&
Private Const CodeLibrary As Long = 4004&
Private Const CodeModuleName As Long = 4005&

Private Phase As String

' What the compiler is doing, for a message about an internal error.
Public Function CurrentPhase() As String
    If Len(Phase) = 0& Then CurrentPhase = "starting" Else CurrentPhase = Phase
End Function

Public Function Run(Arguments() As String, ByVal Count As Long) As Long
    Dim Index As Long
    Dim Word As String
    Dim ProjectPath As String
    Dim OutputPath As String
    Dim RootFolder As String
    Dim LlvmFolder As String

    Phase = "reading the command line"
    Index = 0&
    Do While Index < Count
        Word = Arguments(Index)
        If TextTools.AsciiLower(Word) = "/out" Or TextTools.AsciiLower(Word) = "/root" Or TextTools.AsciiLower(Word) = "/llvm" Then
            If Index + 1& >= Count Then
                Run = Usage("missing value after " & Word)
                Exit Function
            End If
            If TextTools.AsciiLower(Word) = "/out" Then OutputPath = HostFiles.FullPath(Arguments(Index + 1&))
            If TextTools.AsciiLower(Word) = "/root" Then RootFolder = HostFiles.FullPath(Arguments(Index + 1&))
            If TextTools.AsciiLower(Word) = "/llvm" Then LlvmFolder = HostFiles.FullPath(Arguments(Index + 1&))
            Index = Index + 2&
        ElseIf Left$(Word, 1&) = "/" Or Left$(Word, 1&) = "-" Then
            Run = Usage("unknown option " & Word)
            Exit Function
        ElseIf Len(ProjectPath) > 0& Then
            Run = Usage("more than one project named")
            Exit Function
        Else
            ProjectPath = HostFiles.FullPath(Word)
            Index = Index + 1&
        End If
    Loop
    If Len(ProjectPath) = 0& Then
        Run = Usage("no project named")
        Exit Function
    End If
    Run = Build(ProjectPath, OutputPath, RootFolder, LlvmFolder)
End Function

Private Function Usage(Problem As String) As Long
    HostConsole.WriteError "error: " & Problem & ChrW$(13&) & ChrW$(10&) & "usage: UBE <project.UBE> [/out <program.exe>] [/root <folder>] [/llvm <folder>]" & ChrW$(13&) & ChrW$(10&)
    Usage = ExitCannotBuild
End Function

' Stops the build with a message about something outside the program.
Private Function CannotBuild(Message As String) As Long
    HostConsole.WriteError "error: " & Message & ChrW$(13&) & ChrW$(10&)
    CannotBuild = ExitCannotBuild
End Function

' The folder that holds std-lib (the library): /root, or the first folder
' above the compiler that has std-lib/UBECore.UBE.
Private Function LibraryProject(RootFolder As String) As String
    Dim Folder As String
    Dim Candidate As String
    LibraryProject = ""
    If Len(RootFolder) > 0& Then
        Candidate = HostFiles.JoinPath(HostFiles.JoinPath(RootFolder, "std-lib"), "UBECore.UBE")
        If HostFiles.FileExists(Candidate) Then LibraryProject = Candidate
        Exit Function
    End If
    Folder = HostFiles.ParentFolder(HostFiles.ExecutablePath())
    Do While Len(Folder) > 0&
        Candidate = HostFiles.JoinPath(HostFiles.JoinPath(Folder, "std-lib"), "UBECore.UBE")
        If HostFiles.FileExists(Candidate) Then
            LibraryProject = Candidate
            Exit Function
        End If
        Folder = HostFiles.ParentFolder(Folder)
    Loop
End Function

Private Function Build(ProjectPath As String, OutputPath As String, RootFolder As String, LlvmFolder As String) As Long
    Dim LibraryPath As String
    Dim ProjectType As Long
    Dim ProjectName As String
    Dim LibraryType As Long
    Dim LibraryName As String
    Dim Message As String
    Dim Ok As Boolean
    Dim ModuleNodes() As Long
    Dim ModuleSymbols() As Long
    Dim File As Long
    Dim MainSymbol As Long
    Dim ProcessEnd As Long
    Dim BuildFolder As String
    Dim Inputs() As String
    Dim InputCount As Long
    Dim LlvmText As String
    Dim LlvmPath As String
    Dim ObjectPath As String
    Dim LlvmTexts() As String

    Phase = "reading the projects"
    Diagnostics.ClearDiagnostics
    SourceFiles.ClearFiles
    Tokens.ClearTokens
    SyntaxTree.ClearNodes
    Symbols.ClearSymbols

    If Not HostFiles.FileExists(ProjectPath) Then
        Build = CannotBuild("the project " & ProjectPath & " does not exist")
        Exit Function
    End If
    LibraryPath = LibraryProject(RootFolder)
    If Len(LibraryPath) = 0& Then
        Build = CannotBuild("the library (std-lib\UBECore.UBE) was not found; name the folder that holds std-lib with /root")
        Exit Function
    End If
    If Not BuildTools.FindTools(LlvmFolder, Message) Then
        Build = CannotBuild(Message)
        Exit Function
    End If

    Ok = ProjectFile.ReadProject(ProjectPath, SourceFiles.ProjectProgram, ProjectType, ProjectName)
    If Ok And ProjectType <> ProjectFile.ProjectTypeExe Then
        Diagnostics.ReportGeneral ProjectPath, CodeLibrary, "only a program (Type=Exe) can be built yet"
        Ok = False
    End If
    If Not ProjectFile.ReadProject(LibraryPath, SourceFiles.ProjectLibrary, LibraryType, LibraryName) Then Ok = False
    If Not Ok Then
        Diagnostics.WriteAll
        Build = ExitProgramErrors
        Exit Function
    End If

    ' Read, scan and parse every module, then enter its declarations.
    ReDim ModuleNodes(0& To SourceFiles.FileCount())
    ReDim ModuleSymbols(0& To SourceFiles.FileCount())
    For File = 0& To SourceFiles.FileCount() - 1&
        Phase = "reading " & SourceFiles.FilePath(File)
        If ReadSource(File) Then
            Phase = "parsing " & SourceFiles.FilePath(File)
            Tokens.ScanSourceFile File
            ModuleNodes(File) = Parser.ParseFile(File)
            ModuleSymbols(File) = AddModule(File, ModuleNodes(File))
        End If
        If Diagnostics.TooManyErrors() Then Exit For
    Next
    Phase = "collecting declarations"
    For File = 0& To SourceFiles.FileCount() - 1&
        If ModuleSymbols(File) <> 0& Then Symbols.CollectModule ModuleSymbols(File), ModuleNodes(File)
    Next
    MainSymbol = FindMain(ProjectPath)
    ProcessEnd = FindProcessEnd(LibraryPath)

    ' Check and write every module.
    If Len(OutputPath) = 0& Then OutputPath = HostFiles.JoinPath(HostFiles.ParentFolder(ProjectPath), ProjectName & ".exe")
    BuildFolder = HostFiles.JoinPath(HostFiles.ParentFolder(OutputPath), ProjectName & ".build")
    ReDim Inputs(0& To SourceFiles.FileCount() + 8&)
    ReDim LlvmTexts(0& To SourceFiles.FileCount())
    For File = 0& To SourceFiles.FileCount() - 1&
        If ModuleSymbols(File) <> 0& And Not Diagnostics.TooManyErrors() Then
            Phase = "checking " & SourceFiles.FilePath(File)
            LlvmTexts(File) = LlvmWriter.WriteModule(ModuleSymbols(File), ModuleNodes(File), MainSymbol, ProcessEnd)
        End If
    Next
    If Diagnostics.ErrorCount() > 0& Then
        Diagnostics.WriteAll
        Build = ExitProgramErrors
        Exit Function
    End If

    Phase = "writing " & BuildFolder
    If Not HostFiles.CreateFolder(BuildFolder, Message) Then
        Build = CannotBuild("could not make the folder " & BuildFolder & ": " & Message)
        Exit Function
    End If
    For File = 0& To SourceFiles.FileCount() - 1&
        LlvmPath = HostFiles.JoinPath(BuildFolder, TextTools.LongText(File) & "." & Symbols.SpellingOf(ModuleSymbols(File)) & ".ll")
        ObjectPath = HostFiles.JoinPath(BuildFolder, TextTools.LongText(File) & "." & Symbols.SpellingOf(ModuleSymbols(File)) & ".obj")
        LlvmText = LlvmTexts(File)
        If Not HostFiles.WriteTextFile(LlvmPath, LlvmText, Message) Then
            Build = CannotBuild("could not write " & LlvmPath & ": " & Message)
            Exit Function
        End If
        Phase = "compiling " & LlvmPath
        If Not BuildTools.CompileModule(LlvmPath, ObjectPath, Message) Then
            HostConsole.WriteError "internal compiler error: " & Message & ChrW$(13&) & ChrW$(10&)
            Build = ExitInternalError
            Exit Function
        End If
        Inputs(InputCount) = ObjectPath
        InputCount = InputCount + 1&
    Next

    Phase = "making import libraries"
    If Not MakeImports(BuildFolder, Inputs, InputCount, Message) Then
        Build = CannotBuild(Message)
        Exit Function
    End If
    Phase = "linking " & OutputPath
    If Not BuildTools.LinkProgram(Inputs, InputCount, OutputPath, Message) Then
        Build = CannotBuild(Message)
        Exit Function
    End If
    Phase = ""
    Build = ExitBuilt
End Function

Private Function ReadSource(ByVal File As Long) As Boolean
    Dim Bytes() As Byte
    Dim Count As Long
    Dim Message As String
    Dim Text As String
    ReadSource = False
    If Not HostFiles.ReadAllBytes(SourceFiles.FilePath(File), Bytes, Count, Message) Then
        Diagnostics.ReportGeneral SourceFiles.FilePath(File), CodeModuleName, "could not read the file: " & Message
        Exit Function
    End If
    If Not SourceText.DecodeSource(Bytes, Count, Text, Message) Then
        Diagnostics.ReportGeneral SourceFiles.FilePath(File), CodeModuleName, Message
        Exit Function
    End If
    SourceFiles.SetFileText File, Text
    ReadSource = True
End Function

' Makes the module's symbol, named by its Attribute VB_Name (or, without
' one, by the name its project gives it). 0 after an error.
Private Function AddModule(ByVal File As Long, ByVal ModuleNode As Long) As Long
    Dim Member As Long
    Dim Name As String
    Dim Token As Long
    Name = SourceFiles.FileListedName(File)
    Token = Tokens.FileFirstToken(File)
    Member = SyntaxTree.ChildA(ModuleNode)
    Do While Member <> 0&
        If SyntaxTree.KindOf(Member) = SyntaxTree.NodeAttribute Then
            If TextTools.AsciiLower(Tokens.TokenNameText(SyntaxTree.ChildA(Member))) = "vb_name" Then
                If Tokens.TokenKind(SyntaxTree.ChildC(Member)) = Tokens.TokenText Then
                    Name = Tokens.TokenTextValue(SyntaxTree.ChildC(Member))
                    Token = SyntaxTree.ChildA(Member)
                End If
            End If
        End If
        Member = SyntaxTree.NextOf(Member)
    Loop
    If Not ValidName(Name) Then
        Diagnostics.ReportToken Token, CodeModuleName, "the module name " & Name & " is not a valid name"
        AddModule = 0&
        Exit Function
    End If
    If Symbols.FindModule(TextTools.AsciiLower(Name), SourceFiles.FileProject(File)) <> 0& Then
        Diagnostics.ReportToken Token, CodeModuleName, "Duplicate module name " & Name
        AddModule = 0&
        Exit Function
    End If
    AddModule = Symbols.AddSymbol(Symbols.SymbolModule, Token, Name, 0&, SourceFiles.FileProject(File))
End Function

Private Function ValidName(Name As String) As Boolean
    Dim Index As Long
    Dim Code As Long
    ValidName = False
    If Len(Name) = 0& Then Exit Function
    For Index = 1& To Len(Name)
        Code = AscW(Mid$(Name, Index, 1&)) And 65535&
        If Not (TextTools.IsAsciiLetter(Code) Or TextTools.IsOtherLetter(Code)) Then
            If Index = 1& Then Exit Function
            If Not (TextTools.IsDigit(Code) Or Code = 95&) Then Exit Function
        End If
    Next
    ValidName = True
End Function

' The program's Main: Sub Main() or Function Main() As Long (definition 3.9).
Private Function FindMain(ProjectPath As String) As Long
    Dim Symbol As Long
    Dim Found As Long
    For Symbol = 1& To Symbols.SymbolCount() - 1&
        If Symbols.KindOf(Symbol) = Symbols.SymbolProcedure And Symbols.ProjectOf(Symbol) = SourceFiles.ProjectProgram Then
            If Symbols.LowerOf(Symbol) = "main" Then
                If Found <> 0& Then
                    Diagnostics.ReportToken Symbols.TokenOf(Symbol), CodeMain, "Ambiguous name detected: Main"
                Else
                    Found = Symbol
                End If
            End If
        End If
    Next
    If Found = 0& Then
        Diagnostics.ReportGeneral ProjectPath, CodeMain, "Must have startup form or Sub Main()"
    ElseIf Symbols.ParameterCountOf(Found) <> 0& Then
        Diagnostics.ReportToken Symbols.TokenOf(Found), CodeMain, "Main must be Sub Main() or Function Main() As Long"
        Found = 0&
    ElseIf Symbols.IsFunctionSymbol(Found) And Symbols.DataTypeOf(Found) <> Symbols.TypeLong Then
        Diagnostics.ReportToken Symbols.TokenOf(Found), CodeMain, "Main must be Sub Main() or Function Main() As Long"
        Found = 0&
    End If
    FindMain = Found
End Function

' The library's Sub ProcessEnd(ByVal ExitCode As Long).
Private Function FindProcessEnd(LibraryPath As String) As Long
    Dim Symbol As Long
    Dim Parameter As Long
    For Symbol = 1& To Symbols.SymbolCount() - 1&
        If Symbols.KindOf(Symbol) = Symbols.SymbolProcedure And Symbols.ProjectOf(Symbol) = SourceFiles.ProjectLibrary Then
            If Symbols.LowerOf(Symbol) = "processend" And Symbols.VisibilityOf(Symbol) = SyntaxTree.VisibilityPublic And Not Symbols.IsFunctionSymbol(Symbol) Then
                If Symbols.ParameterCountOf(Symbol) = 1& Then
                    Parameter = Symbols.FirstParameterOf(Symbol)
                    If Symbols.PassingOf(Parameter) = SyntaxTree.PassByVal And Symbols.DataTypeOf(Parameter) = Symbols.TypeLong Then
                        FindProcessEnd = Symbol
                        Exit Function
                    End If
                End If
            End If
        End If
    Next
    Diagnostics.ReportGeneral LibraryPath, CodeLibrary, "the library has no Public Sub ProcessEnd(ByVal ExitCode As Long)"
    FindProcessEnd = 0&
End Function

' One import library per DLL, from the Declares the program calls; adds
' each to Inputs.
Private Function MakeImports(BuildFolder As String, Inputs() As String, InputCount As Long, Message As String) As Boolean
    Dim Symbol As Long
    Dim Other As Long
    Dim Dll As String
    Dim Names As TextBuilder
    Dim Done() As Boolean
    Dim Listed As String
    Dim DefinitionPath As String
    Dim LibraryPath As String
    Dim Count As Long
    MakeImports = False
    ReDim Done(0& To Symbols.SymbolCount())
    For Symbol = 1& To Symbols.SymbolCount() - 1&
        If Symbols.KindOf(Symbol) = Symbols.SymbolDeclare And Symbols.IsUsed(Symbol) And Not Done(Symbol) Then
            Dll = TextTools.AsciiLower(LlvmWriter.LibraryFile(Symbol))
            TextBuffer.TextClear Names
            Listed = "|"
            For Other = Symbol To Symbols.SymbolCount() - 1&
                If Symbols.KindOf(Other) = Symbols.SymbolDeclare And Symbols.IsUsed(Other) And Not Done(Other) Then
                    If TextTools.AsciiLower(LlvmWriter.LibraryFile(Other)) = Dll Then
                        Done(Other) = True
                        If InStr(Listed, "|" & LlvmWriter.ImportName(Other) & "|") = 0& Then
                            Listed = Listed & LlvmWriter.ImportName(Other) & "|"
                            TextBuffer.TextLine Names, "  " & LlvmWriter.ImportName(Other)
                        End If
                    End If
                End If
            Next
            DefinitionPath = HostFiles.JoinPath(BuildFolder, "imports" & TextTools.LongText(Count) & ".def")
            LibraryPath = HostFiles.JoinPath(BuildFolder, "imports" & TextTools.LongText(Count) & ".lib")
            Count = Count + 1&
            If Not BuildTools.MakeImportLibrary(LlvmWriter.LibraryFile(Symbol), TextBuffer.TextOf(Names), DefinitionPath, LibraryPath, Message) Then Exit Function
            If InputCount > UBound(Inputs) Then ReDim Preserve Inputs(0& To InputCount * 2&)
            Inputs(InputCount) = LibraryPath
            InputCount = InputCount + 1&
        End If
    Next
    MakeImports = True
End Function
