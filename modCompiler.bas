Attribute VB_Name = "modCompiler"
'Compiles one source file into a program: read, decode, tokens, tree, checks, LLVM IR, program.
Option Explicit

'Compiles SourcePath into the program OutputPath, writes the messages and returns the exit code.
Public Function CompileProgram(ByVal SourcePath As String, ByVal OutputPath As String) As Long
  Dim Unit As SourceUnit
  Dim Bytes() As Byte
  Dim Count As Long
  Dim ErrorCode As Long
  Dim MainNode As Long
  Dim IRText As String
  Dim Problem As String
  Dim Result As Long

  Unit.Path = SourcePath
  ErrorCode = HostReadFile(SourcePath, Bytes, Count)
  If (ErrorCode <> 0) Then
    HostWriteError "Error: The source file """ & SourcePath & """ cannot be read: " & HostErrorText(ErrorCode)
    CompileProgram = EXIT_CANNOT_RUN
    Exit Function
  End If
  DecodeSource Unit, Bytes, Count
  Erase Bytes
  If Not HasError(Unit) Then ScanTokens Unit
  If Not HasError(Unit) Then ParseModule Unit
  If Not HasError(Unit) Then MainNode = CheckProgram(Unit)
  If HasError(Unit) Then
    HostWriteError ErrorMessage(Unit)
    CompileProgram = EXIT_SOURCE_REJECTED
    Exit Function
  End If

  IRText = EmitProgram(Unit, MainNode) & vbLf & HostStartupIR(Unit.Nodes(MainNode).Kind = NODE_FUNCTION)
  Result = HostMakeProgram(IRText, OutputPath, Problem)
  If (Result = EXIT_INTERNAL_ERROR) Then
    HostWriteError "Internal error in UBE: " & Problem
  ElseIf (Result <> 0) Then
    HostWriteError "Error: " & Problem
  End If
  CompileProgram = Result
End Function
