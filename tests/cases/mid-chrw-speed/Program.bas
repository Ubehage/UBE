Declare Function GetTickCount Lib "kernel32" () As Long
Sub Main()
  Dim S As String
  Dim I As Long
  Dim T As Long
  Console.Show
  S = String$(128, "a")
  T = GetTickCount()
  For I = 1 To 20000000
    Mid$(S, ((I And 127) + 1), 1) = ChrW$(65 + (I And 15))
  Next I
  T = (GetTickCount() - T)
  If (T < 500) Then Console.WriteLine "fast " & Left$(S, 20) Else Console.WriteLine "slow " & Left$(S, 20) & " " & T & " ms"
End Sub
