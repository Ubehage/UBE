Attribute VB_Name = "ProjectFile"
' Reads a project file (.UBE), which has VB6's .vbp form (decision 1):
'   Type=Exe or Type=Library
'   Name=TheName
'   Module=ModuleName; path\to\file.bas
' Other lines of a .vbp are allowed and passed over; a form or class line is
' "not supported yet".
Option Explicit

Public Const ProjectTypeNone As Long = 0&
Public Const ProjectTypeExe As Long = 1&
Public Const ProjectTypeLibrary As Long = 2&

Private Const CodeProjectRead As Long = 4001&
Private Const CodeProjectLine As Long = 4002&
Private Const CodeNotSupported As Long = 9001&

' Reads the project at Path and adds its modules to the source files as
' Project. Gives its type and name. False after an error was reported.
Public Function ReadProject(Path As String, ByVal Project As Long, ProjectType As Long, ProjectName As String) As Boolean
    Dim Bytes() As Byte
    Dim Count As Long
    Dim Message As String
    Dim Text As String
    Dim Folder As String
    Dim Position As Long
    Dim LineEnd As Long
    Dim LineText As String
    Dim LineNumber As Long
    Dim Ok As Boolean

    ReadProject = False
    ProjectType = ProjectTypeNone
    ProjectName = ""
    If Not HostFiles.ReadAllBytes(Path, Bytes, Count, Message) Then
        Diagnostics.ReportGeneral Path, CodeProjectRead, "could not read the project: " & Message
        Exit Function
    End If
    If Not SourceText.DecodeSource(Bytes, Count, Text, Message) Then
        Diagnostics.ReportGeneral Path, CodeProjectRead, Message
        Exit Function
    End If
    Folder = HostFiles.ParentFolder(Path)
    Ok = True
    Position = 1&
    Do While Position <= Len(Text)
        LineEnd = Position
        Do While LineEnd <= Len(Text)
            If Mid$(Text, LineEnd, 1&) = ChrW$(13&) Or Mid$(Text, LineEnd, 1&) = ChrW$(10&) Then Exit Do
            LineEnd = LineEnd + 1&
        Loop
        LineText = TextTools.TrimSpaces(Mid$(Text, Position, LineEnd - Position))
        LineNumber = LineNumber + 1&
        If Not ReadLine(LineText, Path, LineNumber, Folder, Project, ProjectType, ProjectName) Then Ok = False
        If LineEnd < Len(Text) Then
            If Mid$(Text, LineEnd, 2&) = ChrW$(13&) & ChrW$(10&) Then LineEnd = LineEnd + 1&
        End If
        Position = LineEnd + 1&
    Loop
    If ProjectType = ProjectTypeNone Then
        Diagnostics.ReportGeneral Path, CodeProjectLine, "the project has no Type line (Type=Exe or Type=Library)"
        Ok = False
    End If
    If Len(ProjectName) = 0& Then
        Diagnostics.ReportGeneral Path, CodeProjectLine, "the project has no Name line"
        Ok = False
    End If
    ReadProject = Ok
End Function

Private Function ReadLine(LineText As String, Path As String, ByVal LineNumber As Long, Folder As String, ByVal Project As Long, ProjectType As Long, ProjectName As String) As Boolean
    Dim Equal As Long
    Dim Key As String
    Dim Value As String
    Dim Semicolon As Long
    Dim Place As String
    Dim Ignored As Long
    ReadLine = True
    If Len(LineText) = 0& Then Exit Function
    If Left$(LineText, 1&) = "[" Or Left$(LineText, 1&) = "'" Then Exit Function
    Place = Path & "(" & TextTools.LongText(LineNumber) & ")"
    Equal = InStr(LineText, "=")
    If Equal = 0& Then Exit Function
    Key = TextTools.AsciiLower(TextTools.TrimSpaces(Left$(LineText, Equal - 1&)))
    Value = TextTools.TrimSpaces(Mid$(LineText, Equal + 1&))
    If Len(Value) >= 2& Then
        If Left$(Value, 1&) = """" And Right$(Value, 1&) = """" Then Value = Mid$(Value, 2&, Len(Value) - 2&)
    End If
    Select Case Key
    Case "type"
        Select Case TextTools.AsciiLower(Value)
        Case "exe": ProjectType = ProjectTypeExe
        Case "library": ProjectType = ProjectTypeLibrary
        Case Else
            Diagnostics.ReportGeneral Place, CodeNotSupported, "the project type " & Value & " is not supported yet"
            ReadLine = False
        End Select
    Case "name"
        ProjectName = Value
    Case "module"
        Semicolon = InStr(Value, ";")
        If Semicolon = 0& Then
            Diagnostics.ReportGeneral Place, CodeProjectLine, "expected Module=Name; path"
            ReadLine = False
            Exit Function
        End If
        Ignored = SourceFiles.AddFile(HostFiles.ResolvePath(Folder, TextTools.TrimSpaces(Mid$(Value, Semicolon + 1&))), TextTools.TrimSpaces(Left$(Value, Semicolon - 1&)), Project)
    Case "form", "class", "usercontrol", "propertypage", "userdocument", "designer", "reference", "object"
        Diagnostics.ReportGeneral Place, CodeNotSupported, "a " & Key & " line is not supported yet"
        ReadLine = False
    End Select
End Function
