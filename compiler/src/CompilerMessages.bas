UBE SOURCE 1 MODULE
Attribute UBE_Name = "CompilerMessages"
' Formats bounded command diagnostics and success markers without shared mutable state.

Public Const UsageError As Long = 1
Public Const LoadError As Long = 2
Public Const AssetError As Long = 3
Public Const OutputError As Long = 4
Public Const CompileError As Long = 5
Public Const BackendError As Long = 6
Public Const PublicationError As Long = 7
Public Const CleanupError As Long = 8
Public Const InternalError As Long = 9
Public Const CleanupWarning As Long = 10
Public Const DebugInformationWarning As Long = 11
Public Const CancelledError As Long = 12

Private Const MaximumPathBytes As Long = 4096
' Room for the longest message, three numbers, a path, a source position and the conflict advice.
Private Const DiagnosticCapacity As Long = 5120
Private Const MaximumToolDetailBytes As Long = 8192
' Room for a tool label, the detail and the truncation note.
Private Const ToolDiagnosticCapacity As Long = 8256

' Selects the message for a diagnostic kind; an unknown kind is reported as an internal error.
Private Function MessageText(ByVal Kind As Long) As Long
    MessageText = CompilerText.MessageInternalError
    If Kind = UsageError Then MessageText = CompilerText.MessageUsageError: Exit Function
    If Kind = LoadError Then MessageText = CompilerText.MessageLoadError: Exit Function
    If Kind = AssetError Then MessageText = CompilerText.MessageAssetError: Exit Function
    If Kind = OutputError Then MessageText = CompilerText.MessageOutputError: Exit Function
    If Kind = CompileError Then MessageText = CompilerText.MessageCompileError: Exit Function
    If Kind = BackendError Then MessageText = CompilerText.MessageBackendError: Exit Function
    If Kind = PublicationError Then MessageText = CompilerText.MessagePublicationError: Exit Function
    If Kind = CleanupError Then MessageText = CompilerText.MessageCleanupError: Exit Function
    If Kind = CleanupWarning Then MessageText = CompilerText.MessageCleanupWarning: Exit Function
    If Kind = DebugInformationWarning Then MessageText = CompilerText.MessageDebugInformationWarning: Exit Function
    If Kind = CancelledError Then MessageText = CompilerText.MessageCancelledError: Exit Function
End Function

' Appends a bounded exact byte span to private diagnostic storage.
Private Function Append(ByRef Value() As Byte, ByRef Buffer() As Byte, ByRef Used As Long) As Boolean
    Dim Length As Long
    Length = BufferPrimitives.ByteStorageLength(Value)
    If Used < 0 Or Used > DiagnosticCapacity Then Exit Function
    If Length > DiagnosticCapacity - Used Then Exit Function
    If Not BufferPrimitives.CopyByteRange(Value, 0, Buffer, Used, Length) Then Exit Function
    Used = Used + Length
    Append = True
End Function

' Reports one located failure; false means diagnostic output itself could not complete.
Public Function TryWriteError(ByVal Kind As Long, ByVal Operation As Long, ByVal Code As Long, ByVal Reason As Long, ByRef Path() As Byte, ByVal SourceLine As Long, ByVal SourceColumn As Long) As Boolean
    Dim Buffer() As Byte
    Dim Used As Long
    Dim Failure As Long
    On Error GoTo Failed
    If BufferPrimitives.ByteStorageLength(Path) > MaximumPathBytes Then Exit Function
    If Not BufferPrimitives.TryResizeBytes(Buffer, DiagnosticCapacity, False) Then Exit Function
    If Not CompilerText.TryAppend(MessageText(Kind), Buffer, Used) Then Exit Function
    If Not CompilerText.TryAppend(CompilerText.MessageDetails, Buffer, Used) Then Exit Function
    If Not ByteText.TryAppendInteger(Buffer, Used, Operation) Then Exit Function
    Buffer(Used) = CharacterCodes.Slash: Used = Used + 1
    If Not ByteText.TryAppendInteger(Buffer, Used, Code) Then Exit Function
    Buffer(Used) = CharacterCodes.Slash: Used = Used + 1
    If Not ByteText.TryAppendInteger(Buffer, Used, Reason) Then Exit Function
    Buffer(Used) = CharacterCodes.CloseParenthesis: Used = Used + 1
    Buffer(Used) = CharacterCodes.Space: Used = Used + 1
    If Not Append(Path, Buffer, Used) Then Exit Function
    If SourceLine > 0 Then
        Buffer(Used) = CharacterCodes.Colon: Used = Used + 1
        If Not ByteText.TryAppendInteger(Buffer, Used, SourceLine) Then Exit Function
        Buffer(Used) = CharacterCodes.Colon: Used = Used + 1
        If Not ByteText.TryAppendInteger(Buffer, Used, SourceColumn) Then Exit Function
    End If
    ' Code 19 is an output conflict; it gets advice on how to recover.
    If Code = 19 And (Kind = OutputError Or Kind = PublicationError) Then
        If Not CompilerText.TryAppend(CompilerText.MessageOutputConflict, Buffer, Used) Then Exit Function
    End If
    Buffer(Used) = CharacterCodes.CarriageReturn: Used = Used + 1
    Buffer(Used) = CharacterCodes.LineFeed: Used = Used + 1
    TryWriteError = StandardStreams.TryWriteBytes(StandardStreams.StandardError, Buffer, 0, Used, Failure)
    Exit Function
Failed:
    TryWriteError = False
End Function

' Writes one complete bounded backend detail record; captured bytes are already sanitized.
Public Function TryWriteToolDiagnostic(ByRef Info As NativeBackend.ToolDiagnostic, ByRef Detail() As Byte) As Boolean
    Dim Buffer() As Byte
    Dim Used As Long
    Dim Failure As Long
    Dim Status As Boolean
    On Error GoTo Failed
    If Info.Tool = 0 Then TryWriteToolDiagnostic = True: Exit Function
    If Info.Tool < 1 Or Info.Tool > 2 Then Exit Function
    If Info.Length < 0 Or Info.Length > MaximumToolDetailBytes Then Exit Function
    If Info.Length > BufferPrimitives.ByteStorageLength(Detail) Then Exit Function
    If Not BufferPrimitives.TryResizeBytes(Buffer, ToolDiagnosticCapacity, False) Then Exit Function
    If Info.Tool = 1 Then
        Status = CompilerText.TryAppend(CompilerText.MessageImportToolLabel, Buffer, Used)
    Else
        Status = CompilerText.TryAppend(CompilerText.MessageClangLabel, Buffer, Used)
    End If
    If Info.Length = 0 Then
        Status = CompilerText.TryAppend(CompilerText.MessageUnavailable, Buffer, Used)
    Else
        If Not BufferPrimitives.CopyByteRange(Detail, 0, Buffer, Used, Info.Length) Then Exit Function
        Used = Used + Info.Length
    End If
    If Info.Truncated Then Status = CompilerText.TryAppend(CompilerText.MessageTruncated, Buffer, Used)
    Buffer(Used) = CharacterCodes.CarriageReturn: Used = Used + 1
    Buffer(Used) = CharacterCodes.LineFeed: Used = Used + 1
    TryWriteToolDiagnostic = StandardStreams.TryWriteBytes(StandardStreams.StandardError, Buffer, 0, Used, Failure)
    Exit Function
Failed:
    TryWriteToolDiagnostic = False
End Function

' Writes the exact success marker only after output publication has completed.
Public Function TryWriteSuccess(ByVal Mode As Long) As Boolean
    Dim Text() As Byte
    Dim Failure As Long
    On Error GoTo Failed
    If Mode = 1 Then
        If Not CompilerText.TryCopy(CompilerText.MessageEmitSucceeded, Text) Then Exit Function
    ElseIf Mode = 2 Then
        If Not CompilerText.TryCopy(CompilerText.MessageBuildSucceeded, Text) Then Exit Function
    Else
        Exit Function
    End If
    TryWriteSuccess = StandardStreams.TryWriteBytes(StandardStreams.StandardOutput, Text, 0, BufferPrimitives.ByteStorageLength(Text), Failure)
    Exit Function
Failed:
    TryWriteSuccess = False
End Function
