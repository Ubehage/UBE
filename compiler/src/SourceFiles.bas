Attribute VB_Name = "SourceFiles"
' The source files of a build: the program's modules first, then the
' library's, in the order their project files list them.
Option Explicit

Public Const ProjectProgram As Long = 0&
Public Const ProjectLibrary As Long = 1&

Private Paths() As String
Private Texts() As String
Private Projects() As Long
Private ListedNames() As String
Private Total As Long

Public Sub ClearFiles()
    Total = 0&
    ReDim Paths(0& To 15&)
    ReDim Texts(0& To 15&)
    ReDim Projects(0& To 15&)
    ReDim ListedNames(0& To 15&)
End Sub

' Adds a file and gives its number.
Public Function AddFile(Path As String, ListedName As String, ByVal Project As Long) As Long
    If Total > UBound(Paths) Then
        ReDim Preserve Paths(0& To Total * 2&)
        ReDim Preserve Texts(0& To Total * 2&)
        ReDim Preserve Projects(0& To Total * 2&)
        ReDim Preserve ListedNames(0& To Total * 2&)
    End If
    Paths(Total) = Path
    ListedNames(Total) = ListedName
    Projects(Total) = Project
    Texts(Total) = ""
    AddFile = Total
    Total = Total + 1&
End Function

Public Function FileCount() As Long
    FileCount = Total
End Function

Public Function FilePath(ByVal File As Long) As String
    FilePath = Paths(File)
End Function

Public Function FileListedName(ByVal File As Long) As String
    FileListedName = ListedNames(File)
End Function

Public Function FileProject(ByVal File As Long) As Long
    FileProject = Projects(File)
End Function

Public Sub SetFileText(ByVal File As Long, Text As String)
    Texts(File) = Text
End Sub

Public Function FileText(ByVal File As Long) As String
    FileText = Texts(File)
End Function

' The character code at Position (1-based) of the file's text, or -1 past
' its end.
Public Function CharAt(ByVal File As Long, ByVal Position As Long) As Long
    If Position < 1& Or Position > Len(Texts(File)) Then
        CharAt = -1&
    Else
        CharAt = AscW(Mid$(Texts(File), Position, 1&))
        If CharAt < 0& Then CharAt = CharAt + 65536&
    End If
End Function

Public Function TextRange(ByVal File As Long, ByVal Start As Long, ByVal Length As Long) As String
    TextRange = Mid$(Texts(File), Start, Length)
End Function
