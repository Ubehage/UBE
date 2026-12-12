VERSION 1.0 CLASS
BEGIN
  MultiUse = -1
END
Attribute VB_Name = "Other"
Option Explicit

Public Count As Long

Public Sub Bump(V As Variant)
  V = V + 10
End Sub

Public Property Let Value(NewValue As Variant)
  NewValue = NewValue + 100
End Property
