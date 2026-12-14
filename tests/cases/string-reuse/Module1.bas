Attribute VB_Name = "Module1"
'Short Strings given back are used again: every String keeps its own characters while others of the same and
'other lengths are made, changed, shortened (Val) and freed around it; many short Strings in a row stay fast.
Option Explicit

'Returns the text that slot Index holds in round Round.
Private Function Expected(ByVal Index As Long, ByVal Round As Long) As String
  Dim Length As Long

  Length = (((Index * 7) + (Round * 13)) Mod 90)
  Expected = String$(Length, ChrW$(65 + ((Index + Round) Mod 26))) & CStr(Index)
End Function

Sub Main()
  Dim Texts(0 To 199) As String
  Dim Index As Long
  Dim Round As Long
  Dim Wrong As Long
  Dim Total As Double
  Dim Text As String
  Dim Number As Double

  Console.Show
  For Round = 0 To 49
    For Index = 0 To 199
      If (((Index + Round) Mod 3) <> 0) Then Texts(Index) = Expected(Index, Round)
      If (((Index + Round) Mod 5) = 0) Then Texts(Index) = ""
      Number = Val("  " & CStr(Index) & ".5 rest of the text")
      Total = (Total + Number)
    Next Index
    For Index = 0 To 199
      If (((Index + Round) Mod 5) = 0) Then
        If (Len(Texts(Index)) <> 0) Then Wrong = (Wrong + 1)
      ElseIf (((Index + Round) Mod 3) <> 0) Then
        If (Texts(Index) <> Expected(Index, Round)) Then Wrong = (Wrong + 1)
      End If
    Next Index
  Next Round
  Console.WriteLine "wrong: " & CStr(Wrong)
  Console.WriteLine "sum of Val: " & CStr(Total)
  Total = 0
  For Index = 1 To 3000000
    Text = Left$("abcdefgh", ((Index Mod 8) + 1)) & CStr((Index Mod 100))
    Total = (Total + Len(Text))
  Next Index
  Console.WriteLine "short strings: " & CStr(Total)
End Sub
