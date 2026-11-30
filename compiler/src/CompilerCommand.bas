UBE SOURCE 1 MODULE
Attribute UBE_Name = "CompilerCommand"
' Owns one command request and connects project loading, checked lowering and guarded publication.



' Decodes the admitted command paths and keeps source-independent request state local.
Private Function TryExecute(ByRef CommandLine() As Byte, ByRef Options As CommandOptions.CommandRequest, ByRef Resources As CompilationRequest.RequestResources, ByRef Stage() As Byte, ByRef Ranges() As NativeCompilation.RangeResult) As Boolean
    Dim ManifestPath() As Byte
    Dim OutputPath() As Byte
    Dim ClangInput() As Byte
    Dim Clang() As Byte
    Dim LibraryPath() As Byte
    Dim Report As CompilationRequest.RequestDiagnostic
    Dim ToolInfo As NativeBackend.ToolDiagnostic
    Dim ToolDetail() As Byte
    Dim DiagnosticPath() As Byte
    Dim Found As Boolean
    Dim Completed As Boolean
    Dim Failure As Long
    Dim Status As Boolean
    On Error GoTo Failed
    If Not WindowsArguments.TryReadArgument(CommandLine, 2, ManifestPath, Found) Then GoTo Failed
    If Not Found Then GoTo Failed
    If Options.LibraryArgument <> 0 Then
        If Not WindowsArguments.TryReadArgument(CommandLine, Options.LibraryArgument, LibraryPath, Found) Then GoTo Failed
        If Not Found Then GoTo Failed
    End If
    If Not WindowsArguments.TryReadArgument(CommandLine, 3, OutputPath, Found) Then GoTo Failed
    If Not Found Then GoTo Failed
    If Options.Mode = 2 Then
        If Options.ClangArgument = 0 Then
            ' The documented bootstrap backend default; an explicit --clang argument overrides it.
            If Not CompilerText.TryCopy(CompilerText.ToolPathDefaultClang, ClangInput) Then GoTo Failed
        Else
            If Not WindowsArguments.TryReadArgument(CommandLine, Options.ClangArgument, ClangInput, Found) Then GoTo Failed
            If Not Found Then GoTo Failed
        End If
        If Not WindowsPaths.TryAbsolutePath(ClangInput, Clang, Failure) Then GoTo Failed
    End If
    Completed = CompilationRequest.TryCompileWithLibrary(ManifestPath, OutputPath, Clang, LibraryPath, Options.Mode, NativeCompilation.MaximumWorkers, Options.IsInIDE, Resources, Stage, Ranges, Report, DiagnosticPath, ToolInfo, ToolDetail)
    If Completed Then
        If Report.UnavailableDebugInformation <> 0 Then Status = CompilerMessages.TryWriteError(CompilerMessages.DebugInformationWarning, 0, Report.UnavailableDebugInformation, 0, ManifestPath, 0, 0)
    Else
        Status = CompilerMessages.TryWriteError(Report.Kind, Report.Operation, Report.Code, Report.Reason, DiagnosticPath, Report.SourceLine, Report.SourceColumn)
        If Report.Kind = CompilerMessages.BackendError Then Status = CompilerMessages.TryWriteToolDiagnostic(ToolInfo, ToolDetail)
    End If
    TryExecute = Completed
    Exit Function
Failed:
    Status = CompilerMessages.TryWriteError(CompilerMessages.UsageError, 0, Failure, Err.Number, ManifestPath, 0, 0)
End Function

' Runs one command, reports controlled failures, and never consumes a failed operation's result.
Public Function Main() As Long
    Dim CommandLine() As Byte
    Dim Stage() As Byte
    Dim EmptyPath() As Byte
    Dim Options As CommandOptions.CommandRequest
    Dim Diagnostic As CommandOptions.CommandDiagnostic
    Dim Resources As CompilationRequest.RequestResources
    Dim Ranges() As NativeCompilation.RangeResult
    Dim Count As Long
    Dim Failure As Long
    Dim Kind As Long
    Dim Status As Boolean
    Dim Completed As Boolean
    On Error GoTo Failed
    Main = 1
    If Not BufferPrimitives.TryResizeBytes(CommandLine, 131072, False) Then GoTo Failed
    If Not SystemPrimitives.TryReadCommandLine(CommandLine, Count, Failure) Then GoTo Failed
    If Not BufferPrimitives.TryResizeBytes(CommandLine, Count, True) Then GoTo Failed
    If Not CommandOptions.TryParse(CommandLine, Options, Diagnostic) Then
        Status = CompilerMessages.TryWriteError(CompilerMessages.UsageError, Diagnostic.Argument, Diagnostic.Code, Err.Number, EmptyPath, 0, 0)
        Main = 2
        Exit Function
    End If
    Completed = TryExecute(CommandLine, Options, Resources, Stage, Ranges)
    Failure = 0
    If Not CompilationRequest.TryCleanup(Resources, Stage, Ranges, Failure) Then
        Kind = CompilerMessages.CleanupError
        If Completed Then Kind = CompilerMessages.CleanupWarning
        Status = CompilerMessages.TryWriteError(Kind, 0, Failure, Err.Number, Stage, 0, 0)
    End If
    If Completed Then
        If CompilerMessages.TryWriteSuccess(Options.Mode) Then Main = 0
    End If
    Exit Function
Failed:
    Main = 1
    Status = CompilerMessages.TryWriteError(CompilerMessages.InternalError, 0, Failure, Err.Number, EmptyPath, 0, 0)
    Status = CompilationRequest.TryCleanup(Resources, Stage, Ranges, Failure)
End Function

