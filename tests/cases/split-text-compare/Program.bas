Attribute VB_Name = "Program"
Option Explicit

Sub Main()
  Dim A() As String

  A = Split("a b", " ", -1, vbTextCompare)
End Sub
