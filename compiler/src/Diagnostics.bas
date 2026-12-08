Attribute VB_Name = "Diagnostics"
' Errors found in a program, reported as
'   file(line,column): error UBEnnnn: text
' with VB6's wording where VB6 has one. Codes: 1xxx reading and parsing,
' 2xxx names, 3xxx types and values, 4xxx the project, 9xxx a part of the
' language that is not supported yet.
Option Explicit

Public Const MaximumErrors As Long = 100&

Private Lines() As String
Private Total As Long

Public Sub ClearDiagnostics()
    Total = 0&
    ReDim Lines(0& To 15&)
End Sub

Public Function ErrorCount() As Long
    ErrorCount = Total
End Function

' Reports an error at a place in a source file.
Public Sub ReportAt(ByVal File As Long, ByVal Line As Long, ByVal Column As Long, ByVal Code As Long, Text As String)
    Dim Place As String
    If File >= 0& Then
        Place = SourceFiles.FilePath(File) & "(" & TextTools.LongText(Line) & "," & TextTools.LongText(Column) & "): "
    Else
        Place = ""
    End If
    AddLine Place & "error UBE" & Right$("000" & TextTools.LongText(Code), 4&) & ": " & Text
End Sub

' Reports an error at a token.
Public Sub ReportToken(ByVal Token As Long, ByVal Code As Long, Text As String)
    ReportAt Tokens.TokenFile(Token), Tokens.TokenLine(Token), Tokens.TokenColumn(Token), Code, Text
End Sub

' Reports an error that belongs to no place in a source file (a project file
' or a missing part of the library).
Public Sub ReportGeneral(Place As String, ByVal Code As Long, Text As String)
    If Len(Place) > 0& Then
        AddLine Place & ": error UBE" & Right$("000" & TextTools.LongText(Code), 4&) & ": " & Text
    Else
        AddLine "error UBE" & Right$("000" & TextTools.LongText(Code), 4&) & ": " & Text
    End If
End Sub

Private Sub AddLine(Text As String)
    If Total > UBound(Lines) Then ReDim Preserve Lines(0& To Total * 2&)
    Lines(Total) = Text
    Total = Total + 1&
End Sub

' True once so many errors are reported that the build should stop looking.
Public Function TooManyErrors() As Boolean
    TooManyErrors = Total >= MaximumErrors
End Function

' Writes every error to the error output.
Public Sub WriteAll()
    Dim Index As Long
    Dim Builder As TextBuilder
    For Index = 0& To Total - 1&
        TextBuffer.TextLine Builder, Lines(Index)
    Next
    If Total >= MaximumErrors Then TextBuffer.TextLine Builder, "error: too many errors; the build stopped looking for more"
    HostConsole.WriteError TextBuffer.TextOf(Builder)
End Sub
