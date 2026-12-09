Attribute VB_Name = "modHostBuild"
'The Windows build of a program: the start-up code, then LLVM (llvm-dlltool, clang, lld-link) turns the IR
'into a 64-bit EXE that needs no C library and no runtime DLL. Another system gets its own version.
Option Explicit

'The main thread's stack: its size, given to the linker, and the part kept free below the lowest address a
'call may start from (for the frame of the call itself).
Private Const STACK_SIZE As Long = 67108864     '64 MB
Private Const STACK_SPARE As Long = 1048576     '1 MB

'Returns the IR of the program's start: it makes the main thread's context (zeroed, with the stack limit
'that calls check), calls Main with it and ends the process with Main's value (0 for Sub Main). The context
'is the first thing on the stack, so its address is where the stack starts. The routines for procedures in
'DLLs follow it (LibraryIR).
Public Function HostStartupIR(ByVal MainIsFunction As Boolean) As String
  Dim Text As String

  Text = "declare dllimport void @ExitProcess(i32) noreturn nounwind" & vbLf & vbLf
  Text = Text & "define void @ube_start() noreturn nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  %ctx = alloca [64 x i8], align 16" & vbLf
  Text = Text & "  store [64 x i8] zeroinitializer, ptr %ctx" & vbLf
  Text = Text & "  %stack.top = ptrtoint ptr %ctx to i64" & vbLf
  Text = Text & "  %stack.limit = sub i64 %stack.top, " & CStr(STACK_SIZE - STACK_SPARE) & vbLf
  Text = Text & "  %stack.limitp = getelementptr i8, ptr %ctx, i64 " & CStr(CONTEXT_STACK_LIMIT) & vbLf
  Text = Text & "  store i64 %stack.limit, ptr %stack.limitp" & vbLf
  If MainIsFunction Then
    Text = Text & "  %code = call i32 " & IR_MAIN_NAME & "(ptr %ctx)" & vbLf
    Text = Text & "  call void @ExitProcess(i32 %code)" & vbLf
  Else
    Text = Text & "  call void " & IR_MAIN_NAME & "(ptr %ctx)" & vbLf
    Text = Text & "  call void @ExitProcess(i32 0)" & vbLf
  End If
  Text = Text & "  unreachable" & vbLf & "}" & vbLf
  HostStartupIR = Text & LibraryIR()
End Function

'Returns the IR of the routines that procedures in DLLs (Declare) use (modEmit): load a DLL by its UTF-16
'name, find a procedure in it by its ASCII name or number, and read the system's last error.
Private Function LibraryIR() As String
  Dim Text As String

  Text = vbLf & "declare dllimport ptr @LoadLibraryW(ptr) nounwind" & vbLf
  Text = Text & "declare dllimport ptr @GetProcAddress(ptr, ptr) nounwind" & vbLf
  Text = Text & "declare dllimport i32 @GetLastError() nounwind" & vbLf & vbLf
  Text = Text & "define internal ptr @ube.library.load(ptr %name) nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  %library = call ptr @LoadLibraryW(ptr %name)" & vbLf & "  ret ptr %library" & vbLf & "}" & vbLf & vbLf
  Text = Text & "define internal ptr @ube.library.find(ptr %library, ptr %name) nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  %address = call ptr @GetProcAddress(ptr %library, ptr %name)" & vbLf & "  ret ptr %address" & vbLf & "}" & vbLf & vbLf
  Text = Text & "define internal i32 @ube.library.lasterror() nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  %number = call i32 @GetLastError()" & vbLf & "  ret i32 %number" & vbLf & "}" & vbLf
  LibraryIR = Text
End Function

'Makes the program OutputPath from its IR. Returns 0, or EXIT_CANNOT_RUN or EXIT_INTERNAL_ERROR with the
'reason in Problem. Its temporary files are always removed.
Public Function HostMakeProgram(ByVal IRText As String, ByVal OutputPath As String, ByRef Problem As String) As Long
  Dim ToolFolder As String
  Dim TempFolder As String

  ToolFolder = LlvmFolder()
  If Not (HasTool(ToolFolder, "clang.exe") And HasTool(ToolFolder, "lld-link.exe") And HasTool(ToolFolder, "llvm-dlltool.exe")) Then
    Problem = "LLVM was not found in """ & ToolFolder & """. UBE needs LLVM (clang, lld-link and llvm-dlltool) to make programs."
    HostMakeProgram = EXIT_CANNOT_RUN
    Exit Function
  End If
  TempFolder = HostNewTempFolder()
  If (Len(TempFolder) = 0) Then
    Problem = "No folder for temporary files could be made."
    HostMakeProgram = EXIT_CANNOT_RUN
    Exit Function
  End If
  HostMakeProgram = BuildInFolder(IRText, OutputPath, ToolFolder, TempFolder, Problem)
  HostDeleteFile TempFolder & "program.ll"
  HostDeleteFile TempFolder & "program.obj"
  HostDeleteFile TempFolder & "kernel32.def"
  HostDeleteFile TempFolder & "kernel32.lib"
  HostRemoveFolder TempFolder
End Function

'Runs the LLVM tools in TempFolder. Returns 0, or an exit code with the reason in Problem.
Private Function BuildInFolder(ByVal IRText As String, ByVal OutputPath As String, ByVal ToolFolder As String, ByVal TempFolder As String, ByRef Problem As String) As Long
  Dim ErrorCode As Long

  ErrorCode = HostWriteTextFile(TempFolder & "program.ll", IRText)
  If (ErrorCode = 0) Then ErrorCode = HostWriteTextFile(TempFolder & "kernel32.def", "LIBRARY kernel32.dll" & vbLf & "EXPORTS" & vbLf & "ExitProcess" & vbLf & _
    "LoadLibraryW" & vbLf & "GetProcAddress" & vbLf & "GetLastError" & vbLf)
  If (ErrorCode <> 0) Then
    Problem = "A temporary file in """ & TempFolder & """ cannot be written: " & HostErrorText(ErrorCode)
    BuildInFolder = EXIT_CANNOT_RUN
    Exit Function
  End If
  BuildInFolder = RunTool(ToolFolder & "llvm-dlltool.exe", "-m i386:x86-64 -d " & Quote(TempFolder & "kernel32.def") & " -l " & Quote(TempFolder & "kernel32.lib"), Problem)
  If (BuildInFolder <> 0) Then Exit Function
  BuildInFolder = RunTool(ToolFolder & "clang.exe", "-c -O2 --target=x86_64-pc-windows-msvc -o " & Quote(TempFolder & "program.obj") & " " & Quote(TempFolder & "program.ll"), Problem)
  If (BuildInFolder <> 0) Then Exit Function
  BuildInFolder = RunTool(ToolFolder & "lld-link.exe", "/NOLOGO /ENTRY:ube_start /SUBSYSTEM:CONSOLE /NODEFAULTLIB /STACK:" & CStr(STACK_SIZE) & " /OUT:" & Quote(OutputPath) & " " & _
    Quote(TempFolder & "program.obj") & " " & Quote(TempFolder & "kernel32.lib"), Problem)
End Function

'Runs one LLVM tool. Returns 0, or EXIT_INTERNAL_ERROR with what went wrong in Problem.
Private Function RunTool(ByVal ToolPath As String, ByVal Arguments As String, ByRef Problem As String) As Long
  Dim ErrorCode As Long
  Dim ExitCode As Long
  Dim Output As String

  ErrorCode = HostRunProgram(ToolPath, Arguments, ExitCode, Output)
  If (ErrorCode <> 0) Then
    Problem = """" & ToolPath & """ could not be started: " & HostErrorText(ErrorCode)
    RunTool = EXIT_INTERNAL_ERROR
  ElseIf (ExitCode <> 0) Then
    Problem = """" & ToolPath & """ failed with exit code " & CStr(ExitCode) & ": " & Output
    RunTool = EXIT_INTERNAL_ERROR
  End If
End Function

'Returns LLVM's bin folder with \ at the end. A 32-bit program finds the 64-bit Program Files in ProgramW6432.
Private Function LlvmFolder() As String
  Dim Base As String

  Base = HostEnvironment("ProgramW6432")
  If (Len(Base) = 0) Then Base = HostEnvironment("ProgramFiles")
  LlvmFolder = Base & "\LLVM\bin\"
End Function

'Tells whether a tool exists in a folder.
Private Function HasTool(ByVal Folder As String, ByVal FileName As String) As Boolean
  HasTool = (HostPathKind(Folder & FileName) = PATH_FILE)
End Function

'Returns a path in double quotes, for a command line.
Private Function Quote(ByVal Path As String) As String
  Quote = """" & Path & """"
End Function
