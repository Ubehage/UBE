Attribute VB_Name = "TextBuffer"
' Builds long text without the cost of joining strings in a loop: the text
' grows by doubling and pieces are written in place.
Option Explicit

Public Type TextBuilder
    Text As String
    Length As Long
End Type

Public Sub TextClear(Builder As TextBuilder)
    Builder.Text = ""
    Builder.Length = 0&
End Sub

Public Sub TextAppend(Builder As TextBuilder, Piece As String)
    Dim Needed As Long
    Dim Capacity As Long
    If Len(Piece) = 0& Then Exit Sub
    Needed = Builder.Length + Len(Piece)
    Capacity = Len(Builder.Text)
    If Needed > Capacity Then
        If Capacity < 256& Then Capacity = 256&
        Do While Capacity < Needed
            Capacity = Capacity * 2&
        Loop
        Builder.Text = Builder.Text & Space$(Capacity - Len(Builder.Text))
    End If
    Mid$(Builder.Text, Builder.Length + 1&, Len(Piece)) = Piece
    Builder.Length = Needed
End Sub

' Appends Piece and a line end.
Public Sub TextLine(Builder As TextBuilder, Piece As String)
    TextAppend Builder, Piece
    TextAppend Builder, ChrW$(13&) & ChrW$(10&)
End Sub

Public Function TextOf(Builder As TextBuilder) As String
    TextOf = Left$(Builder.Text, Builder.Length)
End Function
