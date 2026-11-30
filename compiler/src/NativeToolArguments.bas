UBE SOURCE 1 MODULE
Attribute UBE_Name = "NativeToolArguments"
' Builds exact reviewed LLVM tool argv with private counted buffers and no shell.
Private Const MaximumCommandBytes As Long = 131072

' Adds one separator and a fully quoted argument to private bounded construction storage.
Private Function AppendArgument(ByRef Value() As Byte, ByRef Buffer() As Byte, ByRef Used As Long, ByRef Failure As Long) As Boolean
    Dim Length As Long
    On Error GoTo Failed
    Failure = 3
    Length = BufferPrimitives.ByteStorageLength(Value)
    If Used < 0 Or Used >= MaximumCommandBytes Then Exit Function
    If Used > 0 Then
        Buffer(Used) = CharacterCodes.Space
        Used = Used + 1
    End If
    AppendArgument = WindowsArguments.TryAppendQuotedArgument(Value, 0, Length, Buffer, Used)
    Exit Function
Failed:
    Exit Function
End Function

' Appends one fixed argument from the compiler's text catalog.
Private Function AppendFixed(ByVal Text As Long, ByRef Buffer() As Byte, ByRef Used As Long, ByRef Failure As Long) As Boolean
    Dim Value() As Byte
    Failure = 3
    If CompilerText.TryCopy(Text, Value) = False Then Exit Function
    AppendFixed = AppendArgument(Value, Buffer, Used, Failure)
End Function

' Reuses the publication owner's reviewed leaf paths before adding a quoted argument.
Private Function AppendLeaf(ByVal Kind As Long, ByRef Stage() As Byte, ByRef Buffer() As Byte, ByRef Used As Long, ByRef Failure As Long) As Boolean
    Dim Path() As Byte
    If OutputPublication.TryStagePath(Stage, Kind, Path, Failure) = False Then Exit Function
    AppendLeaf = AppendArgument(Path, Buffer, Used, Failure)
End Function

' Validates absolute paths and creates private command storage before any caller result changes.
Private Function BeginCommand(ByRef Application() As Byte, ByRef Stage() As Byte, ByRef Directory() As Byte, ByRef Buffer() As Byte, ByRef Used As Long, ByRef Failure As Long) As Boolean
    Dim ProgramPath() As Byte
    If WindowsPaths.TryNormalizePhysical(Application, ProgramPath, Failure) = False Then Exit Function
    If ProgramPath(BufferPrimitives.ByteStorageLength(ProgramPath) - 1) = 92 Then Failure = 1: BeginCommand = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If WindowsPaths.TryNormalizePhysical(Stage, Directory, Failure) = False Then Exit Function
    Failure = 3
    If BufferPrimitives.TryResizeBytes(Buffer, MaximumCommandBytes, False) = False Then Exit Function
    BeginCommand = AppendArgument(ProgramPath, Buffer, Used, Failure)
End Function

' Publishes independent exact-sized command bytes only after construction succeeds.
Private Function Publish(ByRef Buffer() As Byte, ByVal Used As Long, ByRef Command() As Byte, ByRef Failure As Long) As Boolean
    Failure = 3
    If Used < 1 Or Used > MaximumCommandBytes Then Exit Function
    If BufferPrimitives.TryResizeBytes(Buffer, Used, True) = False Then Exit Function
    If BufferPrimitives.TryCopyBytes(Command, Buffer) = False Then Exit Function
    Failure = 0
    Publish = True
End Function

' Builds the reviewed Windows x64 Clang argv; UTF-16 process limits remain an invocation check.
Public Function TryClangCommand(ByRef Application() As Byte, ByRef Stage() As Byte, ByVal Optimization As Long, ByRef Command() As Byte, ByRef Failure As Long) As Boolean
    Dim Buffer() As Byte
    Dim Directory() As Byte
    Dim Level(0 To 2) As Byte
    Dim Used As Long
    On Error GoTo Failed
    Failure = 1
    If Optimization < 0 Or Optimization > 4 Then TryClangCommand = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If BeginCommand(Application, Stage, Directory, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentTarget, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentLinker, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentNoStandardLibrary, Buffer, Used, Failure) = False Then Exit Function
    ' Spells -O0 to -O3, or -Os for level 4.
    Level(0) = CharacterCodes.MinusSign
    Level(1) = CharacterCodes.UpperO
    Level(2) = CharacterCodes.Digit0 + Optimization
    If Optimization = 4 Then Level(2) = CharacterCodes.LowerS
    If AppendArgument(Level, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentLanguageSwitch, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentIRLanguage, Buffer, Used, Failure) = False Then Exit Function
    If AppendLeaf(OutputPublication.InputIR, Directory, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentLanguageSwitch, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentNativeLanguage, Buffer, Used, Failure) = False Then Exit Function
    If AppendLeaf(OutputPublication.ImportLibrary, Directory, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentOutputSwitch, Buffer, Used, Failure) = False Then Exit Function
    If AppendLeaf(OutputPublication.Executable, Directory, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentExecutableOptions, Buffer, Used, Failure) = False Then Exit Function
    TryClangCommand = Publish(Buffer, Used, Command, Failure)
    Exit Function
Failed:
    Failure = 1
    Exit Function
End Function

' Builds llvm-dlltool argv for the reviewed stage-local kernel32 import definition/archive.
Public Function TryImportCommand(ByRef Application() As Byte, ByRef Stage() As Byte, ByRef Command() As Byte, ByRef Failure As Long) As Boolean
    Dim Buffer() As Byte
    Dim Directory() As Byte
    Dim Used As Long
    On Error GoTo Failed
    Failure = 1
    If BeginCommand(Application, Stage, Directory, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentMachineSwitch, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentMachine, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentDefinitionSwitch, Buffer, Used, Failure) = False Then Exit Function
    If AppendLeaf(OutputPublication.ImportDefinition, Directory, Buffer, Used, Failure) = False Then Exit Function
    If AppendFixed(CompilerText.ToolArgumentLibrarySwitch, Buffer, Used, Failure) = False Then Exit Function
    If AppendLeaf(OutputPublication.ImportLibrary, Directory, Buffer, Used, Failure) = False Then Exit Function
    TryImportCommand = Publish(Buffer, Used, Command, Failure)
    Exit Function
Failed:
    Failure = 1
    Exit Function
End Function

