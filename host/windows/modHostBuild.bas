Attribute VB_Name = "modHostBuild"
'The Windows build of a program: the start-up code, then LLVM (llvm-dlltool, clang, lld-link) turns the IR
'into a 64-bit EXE that needs no C library and no runtime DLL. Another system gets its own version.
Option Explicit

'The main thread's stack: its size, given to the linker, and the part kept free below the lowest address a
'call may start from (for the frame of the call itself).
Private Const STACK_SIZE As Long = 67108864     '64 MB
Private Const STACK_SPARE As Long = 1048576     '1 MB
'The part of the stack the system commits when the program starts: calls within it never need memory the
'program may have used up by then (found 2026-12-12: objects that filled a job's 64 MB ended in a crash when
'their release needed a new stack page).
Private Const STACK_COMMIT As Long = 1048576    '1 MB

'Returns the IR of the program's start: it makes the main thread's context (zeroed, with the stack limit
'that calls check), calls Main with it and ends the process with Main's value (0 for Sub Main). The context
'is the first thing on the stack, so its address is where the stack starts. The routines for procedures in
'DLLs follow it (LibraryIR), then those for arrays' memory (HeapIR). When the program uses Peek or Poke (UsesMemory), their routines follow too
'(MemoryIR), and the start registers the handler that catches their faults.
Public Function HostStartupIR(ByVal MainIsFunction As Boolean, ByVal UsesMemory As Boolean) As String
  Dim Text As String

  Text = "declare dllimport void @ExitProcess(i32) noreturn nounwind" & vbLf & vbLf
  Text = Text & "define void @ube_start() noreturn nounwind {" & vbLf & "entry:" & vbLf
  If UsesMemory Then Text = Text & "  %handler = call ptr @AddVectoredExceptionHandler(i32 1, ptr @ube.memory.handler)" & vbLf
  Text = Text & "  %ctx = alloca [64 x i8], align 16" & vbLf
  Text = Text & "  store [64 x i8] zeroinitializer, ptr %ctx" & vbLf
  Text = Text & "  %stack.top = ptrtoint ptr %ctx to i64" & vbLf
  Text = Text & "  %stack.limit = sub i64 %stack.top, " & CStr(STACK_SIZE - STACK_SPARE) & vbLf
  Text = Text & "  %stack.limitp = getelementptr i8, ptr %ctx, i64 " & CStr(CONTEXT_STACK_LIMIT) & vbLf
  Text = Text & "  store i64 %stack.limit, ptr %stack.limitp" & vbLf
  'Main's frame must fit above the limit too; else the program ends at once with exit code 28 (out of stack
  'space), as a call that does not fit fails with error 28.
  Text = Text & "  %main.frame = load i64, ptr @ube.main.frame" & vbLf
  Text = Text & "  %main.need = add i64 %stack.limit, %main.frame" & vbLf
  Text = Text & "  %main.deep = icmp ult i64 %stack.top, %main.need" & vbLf
  Text = Text & "  br i1 %main.deep, label %deep, label %run" & vbLf
  Text = Text & "deep:" & vbLf
  Text = Text & "  call void @ExitProcess(i32 28)" & vbLf
  Text = Text & "  unreachable" & vbLf
  Text = Text & "run:" & vbLf
  If MainIsFunction Then
    Text = Text & "  %code = call i32 " & IR_MAIN_NAME & "(ptr %ctx)" & vbLf
    Text = Text & "  call void @ube.program.end(ptr %ctx)" & vbLf
    Text = Text & "  call void @ExitProcess(i32 %code)" & vbLf
  Else
    Text = Text & "  call void " & IR_MAIN_NAME & "(ptr %ctx)" & vbLf
    Text = Text & "  call void @ube.program.end(ptr %ctx)" & vbLf
    Text = Text & "  call void @ExitProcess(i32 0)" & vbLf
  End If
  Text = Text & "  unreachable" & vbLf & "}" & vbLf
  Text = Text & LibraryIR() & HeapIR() & RuntimeIR()
  If UsesMemory Then Text = Text & MemoryIR()
  HostStartupIR = Text
End Function

'Returns the routines LLVM's code may call that a C library would have: memset, memcpy and memmove (for
'copying and clearing records) and __chkstk (it touches each page of a frame larger than 4 KB in order, so
'Windows grows the stack). Written in assembly, so LLVM cannot turn them into calls of themselves. Then the
'symbol _fltused, which the C library defines.
Private Function RuntimeIR() As String
  Dim Text As String

  Text = vbLf & AsmLine(".text") & AsmLine(".globl memset") & AsmLine(".globl memcpy") & AsmLine(".globl memmove") & AsmLine(".globl __chkstk")
  'memset(rcx = place, edx = byte, r8 = count): rep stosb; returns the place.
  Text = Text & AsmLine("memset:") & AsmCode("pushq %rdi") & AsmCode("movq %rcx, %rdi") & AsmCode("movq %rcx, %r9") & _
    AsmCode("movl %edx, %eax") & AsmCode("movq %r8, %rcx") & AsmCode("rep stosb") & AsmCode("movq %r9, %rax") & AsmCode("popq %rdi") & AsmCode("retq")
  'memcpy(rcx = to, rdx = from, r8 = count): rep movsb; returns to.
  Text = Text & AsmLine("memcpy:") & AsmCode("pushq %rdi") & AsmCode("pushq %rsi") & AsmCode("movq %rcx, %rax") & AsmCode("movq %rcx, %rdi") & _
    AsmCode("movq %rdx, %rsi") & AsmCode("movq %r8, %rcx") & AsmCode("rep movsb") & AsmCode("popq %rsi") & AsmCode("popq %rdi") & AsmCode("retq")
  'memmove: as memcpy, but backwards (from the last byte) when the places overlap with to after from.
  Text = Text & AsmLine("memmove:") & AsmCode("pushq %rdi") & AsmCode("pushq %rsi") & AsmCode("movq %rcx, %rax") & AsmCode("movq %rcx, %rdi") & _
    AsmCode("movq %rdx, %rsi") & AsmCode("movq %r8, %rcx") & AsmCode("cmpq %rsi, %rdi") & AsmCode("jbe ube.move.forward") & _
    AsmCode("leaq (%rsi,%rcx), %r9") & AsmCode("cmpq %r9, %rdi") & AsmCode("jae ube.move.forward") & _
    AsmCode("leaq -1(%rdi,%rcx), %rdi") & AsmCode("leaq -1(%rsi,%rcx), %rsi") & AsmCode("std") & AsmCode("rep movsb") & AsmCode("cld") & _
    AsmCode("jmp ube.move.done") & AsmLine("ube.move.forward:") & AsmCode("rep movsb") & AsmLine("ube.move.done:") & _
    AsmCode("popq %rsi") & AsmCode("popq %rdi") & AsmCode("retq")
  '__chkstk(rax = frame size): touches every page from the caller's stack pointer down; keeps every register.
  Text = Text & AsmLine("__chkstk:") & AsmCode("pushq %rcx") & AsmCode("pushq %rax") & AsmCode("cmpq $4096, %rax") & _
    AsmCode("leaq 24(%rsp), %rcx") & AsmCode("jb ube.chkstk.last") & AsmLine("ube.chkstk.page:") & AsmCode("subq $4096, %rcx") & _
    AsmCode("testq %rcx, (%rcx)") & AsmCode("subq $4096, %rax") & AsmCode("cmpq $4096, %rax") & AsmCode("ja ube.chkstk.page") & _
    AsmLine("ube.chkstk.last:") & AsmCode("subq %rax, %rcx") & AsmCode("testq %rcx, (%rcx)") & AsmCode("popq %rax") & AsmCode("popq %rcx") & AsmCode("retq")
  '_fltused: a program that uses Singles or Doubles refers to it (the C library's sign that floating point is used).
  Text = Text & vbLf & "@_fltused = dso_local global i32 0" & vbLf
  RuntimeIR = Text
End Function

'Returns one line of module assembly: a label or a directive.
Private Function AsmLine(ByVal Text As String) As String
  AsmLine = "module asm """ & Text & """" & vbLf
End Function

'Returns one instruction of module assembly, indented.
Private Function AsmCode(ByVal Instruction As String) As String
  AsmCode = "module asm ""\09" & Instruction & """" & vbLf
End Function

'Returns the IR of Peek's and Poke's routines (modEmit): @ube.memory.read<bits>(rcx = address, rdx unused,
'r8 = ok) returns what is there; @ube.memory.write<bits>(rcx = address, rdx = value, r8 = ok) writes there.
'They are written in assembly between ube.memory.begin and ube.memory.end, so a fault inside them is known by
'where it happened: the handler (registered first in the chain by the start) sends such a fault to
'ube.memory.fault, which stores 0 at ok and returns 0. Any other fault goes on to Windows as before.
Private Function MemoryIR() As String
  Dim Text As String

  Text = vbLf & "module asm ""\09.text""" & vbLf
  Text = Text & "module asm ""\09.p2align 4""" & vbLf
  Text = Text & "module asm ""ube.memory.begin:""" & vbLf
  Text = Text & MemoryRoutine("read8", "movzbl (%rcx), %eax")
  Text = Text & MemoryRoutine("read16", "movzwl (%rcx), %eax")
  Text = Text & MemoryRoutine("read32", "movl (%rcx), %eax")
  Text = Text & MemoryRoutine("read64", "movq (%rcx), %rax")
  Text = Text & MemoryRoutine("write8", "movb %dl, (%rcx)")
  Text = Text & MemoryRoutine("write16", "movw %dx, (%rcx)")
  Text = Text & MemoryRoutine("write32", "movl %edx, (%rcx)")
  Text = Text & MemoryRoutine("write64", "movq %rdx, (%rcx)")
  Text = Text & "module asm ""ube.memory.fault:""" & vbLf
  Text = Text & "module asm ""\09movb $0, (%r8)""" & vbLf
  Text = Text & "module asm ""\09xorl %eax, %eax""" & vbLf
  Text = Text & "module asm ""\09retq""" & vbLf
  Text = Text & "module asm ""ube.memory.end:""" & vbLf & vbLf
  Text = Text & "declare void @ube.memory.begin()" & vbLf
  Text = Text & "declare void @ube.memory.end()" & vbLf
  Text = Text & "declare void @ube.memory.fault()" & vbLf
  Text = Text & "declare dllimport ptr @AddVectoredExceptionHandler(i32, ptr) nounwind" & vbLf & vbLf
  'The handler gets EXCEPTION_POINTERS: the record (code at 0, address at 16) and the context (Rip at 248).
  'Caught: access violation (C0000005), in-page error (C0000006) and guard page (80000001).
  Text = Text & "define internal i32 @ube.memory.handler(ptr %info) nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  %record = load ptr, ptr %info" & vbLf
  Text = Text & "  %code = load i32, ptr %record" & vbLf
  Text = Text & "  %access = icmp eq i32 %code, -1073741819" & vbLf
  Text = Text & "  %inpage = icmp eq i32 %code, -1073741818" & vbLf
  Text = Text & "  %guard = icmp eq i32 %code, -2147483647" & vbLf
  Text = Text & "  %either = or i1 %access, %inpage" & vbLf
  Text = Text & "  %known = or i1 %either, %guard" & vbLf
  Text = Text & "  br i1 %known, label %where, label %pass" & vbLf
  Text = Text & "where:" & vbLf
  Text = Text & "  %addressp = getelementptr i8, ptr %record, i64 16" & vbLf
  Text = Text & "  %address = load i64, ptr %addressp" & vbLf
  Text = Text & "  %begin = ptrtoint ptr @ube.memory.begin to i64" & vbLf
  Text = Text & "  %end = ptrtoint ptr @ube.memory.end to i64" & vbLf
  Text = Text & "  %low = icmp uge i64 %address, %begin" & vbLf
  Text = Text & "  %high = icmp ult i64 %address, %end" & vbLf
  Text = Text & "  %inside = and i1 %low, %high" & vbLf
  Text = Text & "  br i1 %inside, label %catch, label %pass" & vbLf
  Text = Text & "catch:" & vbLf
  Text = Text & "  %contextp = getelementptr i8, ptr %info, i64 8" & vbLf
  Text = Text & "  %context = load ptr, ptr %contextp" & vbLf
  Text = Text & "  %ripp = getelementptr i8, ptr %context, i64 248" & vbLf
  Text = Text & "  %fault = ptrtoint ptr @ube.memory.fault to i64" & vbLf
  Text = Text & "  store i64 %fault, ptr %ripp" & vbLf
  Text = Text & "  ret i32 -1" & vbLf
  Text = Text & "pass:" & vbLf
  Text = Text & "  ret i32 0" & vbLf & "}" & vbLf
  MemoryIR = Text
End Function

'Returns one routine of MemoryIR: its label, the one instruction that reads or writes, and its return; and its
'declaration for the IR.
Private Function MemoryRoutine(ByVal Name As String, ByVal Instruction As String) As String
  MemoryRoutine = "module asm ""ube.memory." & Name & ":""" & vbLf & "module asm ""\09" & Instruction & """" & vbLf & _
    "module asm ""\09retq""" & vbLf & "declare i64 @ube.memory." & Name & "(i64, i64, ptr)" & vbLf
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

'Returns the IR of the routines for arrays' memory (modEmit): take memory from the process heap, all 0 (null
'when there is none), resize it (new bytes 0), give it back, and end the program. The process heap is about 100 times faster than
'VirtualAlloc for small blocks (31 ns against 3.2 microseconds, measured 2026-12-10), which every ReDim paid, and
'it takes no 64 KB of address space per block; a large block is still given as fresh pages, not written (1 GB
'all 0 as fast as VirtualAlloc). A program that has no dynamic or large array does not call them, so LLVM
'leaves them and their imports out.
Private Function HeapIR() As String
  Dim Text As String

  Text = vbLf & "declare dllimport ptr @GetProcessHeap() nounwind" & vbLf
  Text = Text & "declare dllimport ptr @HeapAlloc(ptr, i32, i64) nounwind" & vbLf
  Text = Text & "declare dllimport i32 @HeapFree(ptr, i32, ptr) nounwind" & vbLf
  Text = Text & "declare dllimport ptr @HeapReAlloc(ptr, i32, ptr, i64) nounwind" & vbLf
  Text = Text & "declare dllimport i64 @HeapSize(ptr, i32, ptr) nounwind" & vbLf & vbLf
  'HEAP_ZERO_MEMORY (8).
  Text = Text & "define internal ptr @ube.heap.allocate(i64 %bytes) nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  %heap = call ptr @GetProcessHeap()" & vbLf
  Text = Text & "  %memory = call ptr @HeapAlloc(ptr %heap, i32 8, i64 %bytes)" & vbLf & "  ret ptr %memory" & vbLf & "}" & vbLf & vbLf
  'HeapReAlloc with HEAP_ZERO_MEMORY gives the added bytes 0 and leaves the block as it was when it fails.
  Text = Text & "define internal ptr @ube.heap.reallocate(ptr %memory, i64 %bytes) nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  %heap = call ptr @GetProcessHeap()" & vbLf
  Text = Text & "  %moved = call ptr @HeapReAlloc(ptr %heap, i32 8, ptr %memory, i64 %bytes)" & vbLf & "  ret ptr %moved" & vbLf & "}" & vbLf & vbLf
  'HeapSize gives the size the block was last given (all of it 0 past what was written), or -1 on failure:
  'then 0, so the caller resizes it.
  Text = Text & "define internal i64 @ube.heap.size(ptr %memory) nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  %heap = call ptr @GetProcessHeap()" & vbLf
  Text = Text & "  %size = call i64 @HeapSize(ptr %heap, i32 0, ptr %memory)" & vbLf
  Text = Text & "  %failed = icmp eq i64 %size, -1" & vbLf
  Text = Text & "  %room = select i1 %failed, i64 0, i64 %size" & vbLf & "  ret i64 %room" & vbLf & "}" & vbLf & vbLf
  Text = Text & "define internal void @ube.heap.free(ptr %memory) nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  %heap = call ptr @GetProcessHeap()" & vbLf
  Text = Text & "  %freed = call i32 @HeapFree(ptr %heap, i32 0, ptr %memory)" & vbLf & "  ret void" & vbLf & "}" & vbLf & vbLf
  Text = Text & "define internal void @ube.exit(i32 %code) noreturn nounwind {" & vbLf & "entry:" & vbLf
  Text = Text & "  call void @ExitProcess(i32 %code)" & vbLf & "  unreachable" & vbLf & "}" & vbLf
  HeapIR = Text
End Function

'Makes the program OutputPath from its IR, the texts in IRParts one after the other (never joined into one String:
'HostWriteTextParts): a console program (IsConsole: it uses the console it is started in,
'or Windows gives it one) or a windowed one (no console until it opens one). Returns 0, or EXIT_CANNOT_RUN or
'EXIT_INTERNAL_ERROR with the reason in Problem. Its temporary files are always removed.
Public Function HostMakeProgram(IRParts() As String, ByVal OutputPath As String, ByVal IsConsole As Boolean, ByRef Problem As String) As Long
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
  HostMakeProgram = BuildInFolder(IRParts, OutputPath, IsConsole, ToolFolder, TempFolder, Problem)
  HostDeleteFile TempFolder & "program.ll"
  HostDeleteFile TempFolder & "program.obj"
  HostDeleteFile TempFolder & "program.exe"
  HostDeleteFile TempFolder & "kernel32.def"
  HostDeleteFile TempFolder & "kernel32.lib"
  HostRemoveFolder TempFolder
End Function

'Runs the LLVM tools in TempFolder. Returns 0, or an exit code with the reason in Problem.
Private Function BuildInFolder(IRParts() As String, ByVal OutputPath As String, ByVal IsConsole As Boolean, ByVal ToolFolder As String, ByVal TempFolder As String, ByRef Problem As String) As Long
  Dim ErrorCode As Long
  Dim Subsystem As String

  ErrorCode = HostWriteTextParts(TempFolder & "program.ll", IRParts)
  If (ErrorCode = 0) Then ErrorCode = HostWriteTextFile(TempFolder & "kernel32.def", "LIBRARY kernel32.dll" & vbLf & "EXPORTS" & vbLf & "ExitProcess" & vbLf & _
    "LoadLibraryW" & vbLf & "GetProcAddress" & vbLf & "GetLastError" & vbLf & "AddVectoredExceptionHandler" & vbLf & "GetProcessHeap" & vbLf & "HeapAlloc" & vbLf & "HeapFree" & vbLf & "HeapReAlloc" & vbLf & "HeapSize" & vbLf)
  If (ErrorCode <> 0) Then
    Problem = "A temporary file in """ & TempFolder & """ cannot be written: " & HostErrorText(ErrorCode)
    BuildInFolder = EXIT_CANNOT_RUN
    Exit Function
  End If
  BuildInFolder = RunTool(ToolFolder & "llvm-dlltool.exe", "-m i386:x86-64 -d " & Quote(TempFolder & "kernel32.def") & " -l " & Quote(TempFolder & "kernel32.lib"), Problem)
  If (BuildInFolder <> 0) Then Exit Function
  BuildInFolder = RunTool(ToolFolder & "clang.exe", "-c -O2 --target=x86_64-pc-windows-msvc -o " & Quote(TempFolder & "program.obj") & " " & Quote(TempFolder & "program.ll"), Problem)
  If (BuildInFolder <> 0) Then Exit Function
  If IsConsole Then Subsystem = "CONSOLE" Else Subsystem = "WINDOWS"
  'The program is linked in the temporary folder and moved into place only when it is there: a link that fails
  'halfway leaves an older program of that name untouched, and a linker that reports success without making the
  'program is not taken at its word (T34 a9).
  BuildInFolder = RunTool(ToolFolder & "lld-link.exe", "/NOLOGO /ENTRY:ube_start /SUBSYSTEM:" & Subsystem & " /NODEFAULTLIB /STACK:" & CStr(STACK_SIZE) & "," & CStr(STACK_COMMIT) & " /OUT:" & Quote(TempFolder & "program.exe") & " " & _
    Quote(TempFolder & "program.obj") & " " & Quote(TempFolder & "kernel32.lib"), Problem)
  If (BuildInFolder <> 0) Then Exit Function
  If (HostPathKind(TempFolder & "program.exe") <> PATH_FILE) Then
    Problem = """" & ToolFolder & "lld-link.exe"" reported success, but the program it was to make is not there; check that LLVM works and " & _
      "that nothing removes new programs from """ & TempFolder & """."
    BuildInFolder = EXIT_CANNOT_RUN
    Exit Function
  End If
  ErrorCode = HostMoveFile(TempFolder & "program.exe", OutputPath)
  If (ErrorCode <> 0) Then
    Problem = "The output program """ & OutputPath & """ cannot be written: " & HostErrorText(ErrorCode)
    BuildInFolder = EXIT_CANNOT_RUN
  End If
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
