Attribute VB_Name = "TokenDump"
' /dump:tokens (Target-Design 5.11, 9.3 "pass dumps"): the tokens of the
' project's own source files as text, for tests. Library files are left out,
' unless the project is the library itself. Each file starts with a line
' "== <path> (<how P1 read it>)"; each token is one line
' "<line>:<column> <kind> <text>", a word with a keyword number as
' "Word(<keyword>)", and CR, LF, tab and \ in the text written \r, \n, \t, \\.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' Writes the dump to the standard output.
Public Sub WriteTokenDump()
    Dim Builder As TextBuilder
    Dim File As Long
    Dim Index As Long
    Dim Token As SourceToken
    Dim Text As String
    Dim Line As Long
    Dim Column As Long
    For File = SourceLoad.FirstModuleIndex() To SourceLoad.FileCount() - 1
        If Not SourceLoad.FileInLibrary(File) Then
            TextBuffer.AppendLine Builder, "== " & SourceLoad.FileShownPath(File) & " (" & SourceLoad.FileEncodingName(File) & ")"
            Text = SourceLoad.FileText(File)
            For Index = 0 To SourceScan.TokenCount(File) - 1
                SourceScan.GetToken File, Index, Token
                SourceLoad.FilePosition File, Token.Start, Line, Column
                TextBuffer.AppendLine Builder, Line & ":" & Column & " " & KindName(Token) & " " & Escaped(Mid$(Text, Token.Start + 1, Token.Length))
            Next
        End If
    Next
    HostConsole.WriteOut TextBuffer.BuiltText(Builder)
End Sub

' A token's kind as the dump writes it.
Private Function KindName(Token As SourceToken) As String
    Dim Keyword As Long
    Select Case Token.Kind
    Case TokenWord
        Keyword = Token.Flags And (SuffixUnit - 1)
        If Keyword <> KeywordNone Then
            KindName = "Word(" & Keywords.KeywordSpelling(Keyword) & ")"
        Else
            KindName = "Word"
        End If
    Case TokenNumber
        KindName = "Number"
    Case TokenString
        KindName = "String"
    Case TokenDate
        KindName = "Date"
    Case TokenComment
        KindName = "Comment"
    Case TokenContinuation
        KindName = "Continuation"
    Case TokenLineEnd
        KindName = "LineEnd"
    Case TokenColon
        KindName = "Colon"
    Case TokenAsmText
        KindName = "AsmText"
    Case TokenInvalid
        KindName = "Invalid"
    Case Else
        KindName = "Symbol"
    End Select
End Function

' Text with CR, LF, tab and \ written as \r, \n, \t and \\.
Private Function Escaped(Text As String) As String
    Escaped = Replace(Replace(Replace(Replace(Text, "\", "\\"), vbCr, "\r"), vbLf, "\n"), vbTab, "\t")
End Function
