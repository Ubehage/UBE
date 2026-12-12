Attribute VB_Name = "Module1"
Option Explicit
Private Function Make() As Class1
  Set Make = New Class1
End Function


Sub Main()
  Set Make().Other = Nothing
End Sub
