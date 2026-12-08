Dim Count As Long
Sub Bump()
  Count = Count + 1
End Sub
Sub Main()
  If Count = 0 Then
    Bump: Bump
  End If
End Sub
