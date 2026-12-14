Attribute VB_Name = "Module1"
'Strings of 64 characters and more given back are kept and used again: every String keeps its own characters
'while others from 1 to 3000 characters are made, grown, shortened in place (Val) and freed around it; a String
'grown one character at a time to 2000, many times over, stays fast.
Option Explicit

Private Declare Function GetTickCount Lib "kernel32" () As Long

'Returns the text that slot Index holds in round Round.
Private Function Expected(ByVal Index As Long, ByVal Round As Long) As String
  Dim Length As Long

  Length = (((Index * 37) + (Round * 101)) Mod 3000)
  Expected = String$(Length, ChrW$(65 + ((Index + Round) Mod 26))) & CStr(Index)
End Function

Sub Main()
  Dim Texts(0 To 99) As String
  Dim Index As Long
  Dim Round As Long
  Dim Wrong As Long
  Dim Total As Double
  Dim Text As String
  Dim Ticks As Long

  Console.Show
  For Round = 0 To 29
    For Index = 0 To 99
      If (((Index + Round) Mod 3) <> 0) Then Texts(Index) = Expected(Index, Round)
      If (((Index + Round) Mod 7) = 0) Then Texts(Index) = Texts(Index) & String$(((Index * 13) Mod 200), "x")
      If (((Index + Round) Mod 5) = 0) Then Texts(Index) = ""
      Total = (Total + Val(String$(((Index * 31) Mod 150), " ") & CStr(Index) & ".25 and more text"))
    Next Index
    For Index = 0 To 99
      If (((Index + Round) Mod 5) = 0) Then
        If (Len(Texts(Index)) <> 0) Then Wrong = (Wrong + 1)
      ElseIf (((Index + Round) Mod 3) <> 0) Then
        Text = Expected(Index, Round)
        If (((Index + Round) Mod 7) = 0) Then Text = Text & String$(((Index * 13) Mod 200), "x")
        If (Texts(Index) <> Text) Then Wrong = (Wrong + 1)
      End If
    Next Index
  Next Round
  Console.WriteLine "wrong: " & CStr(Wrong)
  Console.WriteLine "sum of Val: " & CStr(Total)
  Total = 0
  Ticks = GetTickCount()
  For Round = 1 To 1000
    Text = ""
    For Index = 1 To 2000
      Text = Text & "x"
    Next Index
    Total = (Total + Len(Text))
  Next Round
  Ticks = (GetTickCount() - Ticks)
  If (Ticks < 200) Then
    Console.WriteLine "grown, fast: " & CStr(Total)
  Else
    Console.WriteLine "grown, slow: " & CStr(Total) & " in " & CStr(Ticks) & " ms"
  End If
End Sub
