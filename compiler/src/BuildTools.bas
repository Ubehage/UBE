Attribute VB_Name = "BuildTools"
' Turns the LLVM text into a program with LLVM's tools (decision 7): clang
' compiles each module, llvm-dlltool makes the import libraries for the
' Declares a program calls (decision 6), and lld-link links without any C
' runtime (decision 5).
Option Explicit

Private Const ToolTimeout As Long = 300000&

Private Clang As String
Private Linker As String
Private DllTool As String

' Finds clang, lld-link and llvm-dlltool (in Folder when one is given) and
' checks that LLVM is version 23. False with a message when not.
Public Function FindTools(Folder As String, Message As String) As Boolean
    Dim Arguments(0& To 0&) As String
    Dim Output As String
    Dim ExitCode As Long
    FindTools = False
    Clang = HostProcess.FindTool("clang", Folder)
    Linker = HostProcess.FindTool("lld-link", Folder)
    DllTool = HostProcess.FindTool("llvm-dlltool", Folder)
    If Len(Clang) = 0& Or Len(Linker) = 0& Or Len(DllTool) = 0& Then
        Message = "LLVM 23 was not found (clang, lld-link and llvm-dlltool are needed); install it or name its folder with /llvm"
        Exit Function
    End If
    Arguments(0&) = "--version"
    If Not HostProcess.RunTool(Clang, Arguments, 1&, ToolTimeout, Output, ExitCode, Message) Then Exit Function
    If InStr(Output, "version 23.") = 0& Then
        Message = "LLVM 23 is needed; " & Clang & " says: " & FirstLine(Output)
        Exit Function
    End If
    FindTools = True
End Function

Private Function FirstLine(Text As String) As String
    Dim Index As Long
    For Index = 1& To Len(Text)
        If AscW(Mid$(Text, Index, 1&)) = 13& Or AscW(Mid$(Text, Index, 1&)) = 10& Then
            FirstLine = Left$(Text, Index - 1&)
            Exit Function
        End If
    Next
    FirstLine = Text
End Function

' Compiles one .ll file to an object file. False with the tool's output.
Public Function CompileModule(LlvmPath As String, ObjectPath As String, Message As String) As Boolean
    Dim Arguments(0& To 6&) As String
    Dim Output As String
    Dim ExitCode As Long
    CompileModule = False
    Arguments(0&) = "-c"
    Arguments(1&) = "-O2"
    Arguments(2&) = "--target=x86_64-pc-windows-msvc"
    Arguments(3&) = "-Wno-override-module"
    Arguments(4&) = "-o"
    Arguments(5&) = ObjectPath
    Arguments(6&) = LlvmPath
    If Not HostProcess.RunTool(Clang, Arguments, 7&, ToolTimeout, Output, ExitCode, Message) Then Exit Function
    If ExitCode <> 0& Then
        Message = "clang could not compile " & LlvmPath & ":" & ChrW$(13&) & ChrW$(10&) & Output
        Exit Function
    End If
    CompileModule = True
End Function

' Makes an import library for one DLL from the names a program calls in it.
Public Function MakeImportLibrary(DllName As String, Names As String, DefinitionPath As String, LibraryPath As String, Message As String) As Boolean
    Dim Arguments(0& To 5&) As String
    Dim Output As String
    Dim ExitCode As Long
    Dim Definition As String
    MakeImportLibrary = False
    Definition = "LIBRARY """ & DllName & """" & ChrW$(13&) & ChrW$(10&) & "EXPORTS" & ChrW$(13&) & ChrW$(10&) & Names
    If Not HostFiles.WriteTextFile(DefinitionPath, Definition, Message) Then Exit Function
    Arguments(0&) = "-m"
    Arguments(1&) = "i386:x86-64"
    Arguments(2&) = "-d"
    Arguments(3&) = DefinitionPath
    Arguments(4&) = "-l"
    Arguments(5&) = LibraryPath
    If Not HostProcess.RunTool(DllTool, Arguments, 6&, ToolTimeout, Output, ExitCode, Message) Then Exit Function
    If ExitCode <> 0& Then
        Message = "llvm-dlltool could not make " & LibraryPath & ":" & ChrW$(13&) & ChrW$(10&) & Output
        Exit Function
    End If
    MakeImportLibrary = True
End Function

' Links the object files and import libraries into OutputPath.
Public Function LinkProgram(Inputs() As String, ByVal InputCount As Long, OutputPath As String, Message As String) As Boolean
    Dim Arguments() As String
    Dim Index As Long
    Dim Output As String
    Dim ExitCode As Long
    LinkProgram = False
    ReDim Arguments(0& To InputCount + 6&)
    Arguments(0&) = "/NOLOGO"
    Arguments(1&) = "/OUT:" & OutputPath
    Arguments(2&) = "/ENTRY:ube.program.start"
    Arguments(3&) = "/SUBSYSTEM:CONSOLE"
    Arguments(4&) = "/NODEFAULTLIB"
    Arguments(5&) = "/Brepro"
    Arguments(6&) = "/MACHINE:X64"
    For Index = 0& To InputCount - 1&
        Arguments(7& + Index) = Inputs(Index)
    Next
    If Not HostProcess.RunTool(Linker, Arguments, InputCount + 7&, ToolTimeout, Output, ExitCode, Message) Then Exit Function
    If ExitCode <> 0& Then
        Message = "lld-link could not link " & OutputPath & ":" & ChrW$(13&) & ChrW$(10&) & Output
        Exit Function
    End If
    LinkProgram = True
End Function
