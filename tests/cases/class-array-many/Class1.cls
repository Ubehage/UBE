VERSION 1.0 CLASS
BEGIN
  MultiUse = -1
END
Attribute VB_Name = "Class1"
Option Explicit

Public Other As Class1
Private Name As String

Private Sub Class_Initialize()
  Made = Made + 1
  Name = "object " & Made
End Sub

Private Sub Class_Terminate()
  Ended = Ended + 1
End Sub

Public Function One() As Long
  One = 1
End Function
