Attribute VB_Name = "Module1"
Option Explicit

Private Type Pair
  First As Class1
  N As Long
End Type

Private Function MakePair() As Pair
  Set MakePair.First = New Class1
End Function

Sub Main()
  MakePair().First.Name = "a"
End Sub
