UBE SOURCE 1 MODULE
Attribute UBE_Name = "CompilerAssets"
' Loads reviewed target support beside the running compiler, independently of the working directory.

' Selects an installed support path, relative to the compiler, independently of the working directory.
' Kinds: 1 LLVM templates, 2 runtime text, 3 import definition, 4 managed support manifest, 5 ordinary library.
Private Function RelativePath(ByVal Kind As Long, ByRef Relative() As Byte, ByRef Failure As Long) As Boolean
    Dim Text As Long
    On Error GoTo Failed
    Failure = FileFailures.AllocationFailed
    If Kind = 1 Then
        Text = CompilerText.AssetPathTemplates
    ElseIf Kind = 2 Then
        Text = CompilerText.AssetPathRuntime
    ElseIf Kind = 3 Then
        Text = CompilerText.AssetPathImportDefinition
    ElseIf Kind = 4 Then
        Text = CompilerText.AssetPathManagedSupport
    ElseIf Kind = 5 Then
        Text = CompilerText.AssetPathLibrary
    Else
        Failure = FileFailures.InvalidRequest
        RelativePath = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall)
        Exit Function
    End If
    If Not CompilerText.TryCopy(Text, Relative) Then Exit Function
    RelativePath = True
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Reads one bounded support asset, leaving failed-close ownership with its caller.
Private Function TryReadAsset(ByRef Parent() As Byte, ByVal Kind As Long, ByRef Result() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Relative() As Byte
    Dim Path() As Byte
    On Error GoTo Failed
    If Not RelativePath(Kind, Relative, Failure) Then Exit Function
    If Not WindowsPaths.TryResolveSource(Parent, Relative, Path, Failure) Then Exit Function
    TryReadAsset = FileBytes.TryReadAllBytes(Path, 1048576, Result, Token, Failure)
    Exit Function
Failed:
    Failure = 1
End Function

' Gets the actual executable path as an independent exact-sized byte array.
Private Function TryExecutablePath(ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Executable() As Byte
    Dim Count As Long
    On Error GoTo Failed
    Failure = 8
    If Not BufferPrimitives.TryResizeBytes(Executable, 4096, False) Then Exit Function
    If Not SystemPrimitives.TryExecutablePath(Executable, Count, Failure) Then Exit Function
    If Count < 1 Or Count > 4096 Then Failure = 1: TryExecutablePath = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    Failure = 8
    If Not BufferPrimitives.TryResizeBytes(Executable, Count, True) Then Exit Function
    If Not BufferPrimitives.TryCopyBytes(Result, Executable) Then Exit Function
    Failure = 0
    TryExecutablePath = True
    Exit Function
Failed:
    Failure = 1
End Function

' Returns one protected support input: executable, native assets, or managed source manifest.
Public Function TrySupportPath(ByVal Kind As Long, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Executable() As Byte
    Dim Parent() As Byte
    Dim Relative() As Byte
    On Error GoTo Failed
    If Kind = 0 Then TrySupportPath = TryExecutablePath(Result, Failure): Exit Function
    If Not TryExecutablePath(Executable, Failure) Then Exit Function
    If Not WindowsPaths.TryParent(Executable, Parent, Failure) Then Exit Function
    If Not RelativePath(Kind, Relative, Failure) Then Exit Function
    TrySupportPath = WindowsPaths.TryResolveSource(Parent, Relative, Result, Failure)
    Exit Function
Failed:
    Failure = 1
End Function

' Fills caller-owned request scratch; no asset is usable unless the complete operation succeeds.
Public Function TryLoad(ByRef Catalog() As Byte, ByRef RuntimeText() As Byte, ByRef ImportDefinition() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Executable() As Byte
    Dim Parent() As Byte
    On Error GoTo Failed
    If Token <> 0 Then Failure = 1: TryLoad = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Not TryExecutablePath(Executable, Failure) Then Exit Function
    If Not WindowsPaths.TryParent(Executable, Parent, Failure) Then Exit Function
    If Not TryReadAsset(Parent, 1, Catalog, Token, Failure) Then Exit Function
    If Not TryReadAsset(Parent, 2, RuntimeText, Token, Failure) Then Exit Function
    If Not TryReadAsset(Parent, 3, ImportDefinition, Token, Failure) Then Exit Function
    TryLoad = True
    Exit Function
Failed:
    Failure = 1
End Function

