Attribute VB_Name = "modCompiler"
'Compiles a source file, or a project of several modules, into a program: read, decode, tokens, tree,
'checks, LLVM IR, program. Each module is its own unit; the units only meet where one module's declarations
'are copied into the others, in the project's order.
Option Explicit

Private Const NO_MAIN As String = "The program has no Sub Main() or Function Main() As Long to start in."

'Compiles SourcePath (a .bas, or a .UBE or .vbp project) into the program OutputPath, writes the messages
'and returns the exit code.
Public Function CompileProgram(ByVal SourcePath As String, ByVal OutputPath As String) As Long
  Dim Project As SourceUnit
  Dim Modules() As ProjectModule
  Dim ModuleCount As Long
  Dim Units() As SourceUnit
  Dim Index As Long
  Dim Other As Long
  Dim MainUnit As Long
  Dim MainNode As Long
  Dim Node As Long
  Dim UsesDivide As Boolean
  Dim UsesMemory As Boolean
  Dim ModulesIR As String
  Dim IRText As String
  Dim Problem As String
  Dim Result As Long

  'Which modules make the program.
  If IsProjectPath(SourcePath) Then
    Project.Path = SourcePath
    Result = ReadUnitText(Project, True)
    If (Result <> 0) Then
      CompileProgram = Result
      Exit Function
    End If
    ModuleCount = ReadProject(Project, Modules)
    If HasError(Project) Then
      CompileProgram = Rejected(Project)
      Exit Function
    End If
  Else
    ModuleCount = 1
    ReDim Modules(1 To 1) As ProjectModule
    Modules(1).Path = SourcePath
    Modules(1).Name = FileTitle(SourcePath)
  End If

  'Each module: read, decode, tokens, tree; its name; no two of one name.
  ReDim Units(1 To ModuleCount) As SourceUnit
  For Index = 1 To ModuleCount
    Units(Index).Path = Modules(Index).Path
    Units(Index).Index = Index
    If (Len(Project.Path) > 0) Then
      Problem = ModuleFileProblem(Modules(Index).Path)
      If (Len(Problem) > 0) Then
        SetError Project, Problem, Modules(Index).Line, Modules(Index).Column
        CompileProgram = Rejected(Project)
        Exit Function
      End If
    End If
    Result = ReadUnitText(Units(Index), (Len(Project.Path) = 0))
    If (Result <> 0) Then
      CompileProgram = Result
      Exit Function
    End If
    If Not HasError(Units(Index)) Then ScanTokens Units(Index)
    If Not HasError(Units(Index)) Then ParseModule Units(Index)
    If HasError(Units(Index)) Then
      CompileProgram = Rejected(Units(Index))
      Exit Function
    End If
    Units(Index).ModuleName = AttributeName(Units(Index))
    If (Len(Units(Index).ModuleName) = 0) Then Units(Index).ModuleName = Modules(Index).Name
    For Other = 1 To (Index - 1)
      If (FoldName(Units(Other).ModuleName) = FoldName(Units(Index).ModuleName)) Then
        SetError Project, "There is already a module called " & Units(Index).ModuleName & " (line " & CStr(Modules(Other).Line) & _
          "); each module needs a name of its own (VB6: Name conflicts with existing module).", Modules(Index).Line, Modules(Index).Column
        CompileProgram = Rejected(Project)
        Exit Function
      End If
    Next Other
  Next Index

  'The user-defined types of every module, which any module's declarations may use.
  For Index = 1 To ModuleCount
    If Not CheckTypes(Units(Index)) Then
      CompileProgram = Rejected(Units(Index))
      Exit Function
    End If
  Next Index
  For Index = 1 To ModuleCount
    For Other = 1 To ModuleCount
      If (Other <> Index) Then CopyTypes Units(Index), Units(Other)
    Next Other
  Next Index

  'What each module shows the others; then the one Main.
  For Index = 1 To ModuleCount
    If Not CheckDeclarations(Units(Index)) Then
      CompileProgram = Rejected(Units(Index))
      Exit Function
    End If
  Next Index
  For Index = 1 To ModuleCount
    Node = FindMain(Units(Index))
    If (Node <> 0) Then
      If (MainUnit <> 0) Then
        SetErrorAt Units(Index), Units(Index).Nodes(Node).Extra, "There is already a Main in " & Units(MainUnit).ModuleName & " (line " & _
          CStr(Units(MainUnit).Tokens(Units(MainUnit).Nodes(MainNode).Extra).Line) & "); a program has only one Main (VB6: Ambiguous name detected)."
        CompileProgram = Rejected(Units(Index))
        Exit Function
      End If
      MainUnit = Index
      MainNode = Node
    End If
  Next Index
  If (MainUnit = 0) Then
    If (Len(Project.Path) > 0) Then
      SetError Project, NO_MAIN, 0, 0
      CompileProgram = Rejected(Project)
    Else
      SetError Units(1), NO_MAIN, 0, 0
      CompileProgram = Rejected(Units(1))
    End If
    Exit Function
  End If

  'Every module gets the others' declarations, then its procedures are checked.
  For Index = 1 To ModuleCount
    For Other = 1 To ModuleCount
      If (Other <> Index) Then CopyDeclarations Units(Index), Units(Other)
    Next Other
  Next Index

  'The values of the modules' constants (they may use each other's).
  Index = EvaluateAllConstants(Units, ModuleCount)
  If (Index <> 0) Then
    CompileProgram = Rejected(Units(Index))
    Exit Function
  End If

  For Index = 1 To ModuleCount
    If Not CheckModule(Units(Index)) Then
      CompileProgram = Rejected(Units(Index))
      Exit Function
    End If
  Next Index

  For Index = 1 To ModuleCount
    ModulesIR = ModulesIR & EmitModule(Units(Index), UsesDivide, UsesMemory)
  Next Index
  IRText = EmitShared(UsesDivide) & ModulesIR & vbLf & HostStartupIR(Units(MainUnit).Nodes(MainNode).Kind = NODE_FUNCTION, UsesMemory)
  Result = HostMakeProgram(IRText, OutputPath, Problem)
  If (Result = EXIT_INTERNAL_ERROR) Then
    HostWriteError "Internal error in UBE: " & Problem
  ElseIf (Result <> 0) Then
    HostWriteError "Error: " & Problem
  End If
  CompileProgram = Result
End Function

'Reads and decodes a unit's file. A file that cannot be read gives a message and EXIT_CANNOT_RUN when it is
'the file named on the command line (IsGiven); a module of a project was checked before (ModuleFileProblem).
'Returns 0, or the exit code after writing the message. A decoding error is left in the unit.
Private Function ReadUnitText(Unit As SourceUnit, ByVal IsGiven As Boolean) As Long
  Dim Bytes() As Byte
  Dim Count As Long
  Dim ErrorCode As Long

  ErrorCode = HostReadFile(Unit.Path, Bytes, Count)
  If (ErrorCode <> 0) Then
    If IsGiven Then
      HostWriteError "Error: The source file """ & Unit.Path & """ cannot be read: " & HostErrorText(ErrorCode)
    Else
      HostWriteError "Error: The module file """ & Unit.Path & """ cannot be read: " & HostErrorText(ErrorCode)
    End If
    ReadUnitText = EXIT_CANNOT_RUN
    Exit Function
  End If
  DecodeSource Unit, Bytes, Count
End Function

'Returns why a project's module file cannot be read, or "" when it is a file.
Private Function ModuleFileProblem(ByVal Path As String) As String
  Select Case HostPathKind(Path)
    Case PATH_MISSING
      ModuleFileProblem = "The module file """ & Path & """ does not exist."
    Case PATH_FOLDER
      ModuleFileProblem = "The module """ & Path & """ is a folder, not a file."
  End Select
End Function

'Returns the module's Attribute VB_Name (VB6: it wins over the project's name, measured 2026-12-08), or "".
Private Function AttributeName(Unit As SourceUnit) As String
  Dim Node As Long
  Dim Text As String

  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If (Unit.Nodes(Node).Kind = NODE_ATTRIBUTE) Then
      If (TokenIs(Unit, Unit.Nodes(Node).Extra, "vb_name") And (Unit.Nodes(Node).Flags <> 0)) Then
        Text = TokenText(Unit, Unit.Nodes(Node).Flags)
        If (Len(Text) >= 2) Then AttributeName = Mid$(Text, 2, (Len(Text) - 2))
        Exit Function
      End If
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
End Function

'Returns a file's name without its folder and extension: the name of a module that has none of its own.
Private Function FileTitle(ByVal Path As String) As String
  Dim Index As Long

  For Index = Len(Path) To 1 Step -1
    If ((Mid$(Path, Index, 1) = "\") Or (Mid$(Path, Index, 1) = "/")) Then Exit For
  Next Index
  FileTitle = Mid$(Path, (Index + 1))
  For Index = Len(FileTitle) To 1 Step -1
    If (Mid$(FileTitle, Index, 1) = ".") Then
      FileTitle = Left$(FileTitle, (Index - 1))
      Exit For
    End If
  Next Index
End Function

'Writes a unit's error and returns the exit code for a rejected source.
Private Function Rejected(Unit As SourceUnit) As Long
  HostWriteError ErrorMessage(Unit)
  Rejected = EXIT_SOURCE_REJECTED
End Function
