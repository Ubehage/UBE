Attribute VB_Name = "TextBuffer"
' Large text built piece by piece (Target-Design 5.7): a record and the
' procedures that grow a String by doubling and fill it with Mid$ =. Text
' built with & in a loop is quadratic in VB6 (RB7); this is linear.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

Public Type TextBuilder
    Text As String                  ' the room; only Length characters are used
    Length As Long
End Type

' Empties a builder.
Public Sub ClearText(Builder As TextBuilder)
    Builder.Text = ""
    Builder.Length = 0
End Sub

' Appends text.
Public Sub AppendText(Builder As TextBuilder, Piece As String)
    Dim Needed As Long
    Dim Room As Long
    If Len(Piece) = 0 Then Exit Sub
    Needed = Builder.Length + Len(Piece)
    Room = Len(Builder.Text)
    If Needed > Room Then
        If Room < 256 Then Room = 256
        Do While Room < Needed
            ' Doubling stops below the Long limit; beyond it the room is what
            ' is needed.
            If Room > 1073741823 Then
                Room = Needed
            Else
                Room = Room * 2
            End If
        Loop
        Builder.Text = Left$(Builder.Text, Builder.Length) & Space$(Room - Builder.Length)
    End If
    Mid$(Builder.Text, Builder.Length + 1, Len(Piece)) = Piece
    Builder.Length = Needed
End Sub

' Appends text and a line end (CR LF).
Public Sub AppendLine(Builder As TextBuilder, Piece As String)
    AppendText Builder, Piece
    AppendText Builder, vbCrLf
End Sub

' Text with CR, LF, tab and \ written as \r, \n, \t and \\, so that a piece
' of source shows on one line of a dump.
Public Function EscapedText(Text As String) As String
    EscapedText = Replace(Replace(Replace(Replace(Text, "\", "\\"), vbCr, "\r"), vbLf, "\n"), vbTab, "\t")
End Function

' The text built so far.
Public Function BuiltText(Builder As TextBuilder) As String
    BuiltText = Left$(Builder.Text, Builder.Length)
End Function
