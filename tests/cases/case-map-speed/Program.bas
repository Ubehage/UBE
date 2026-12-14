Declare Function GetTickCount Lib "kernel32" () As Long
'LCase$ and UCase$ of plain text (letters of both cases, digits, signs) 200,000 times each: fast, and right.
Sub Main()
  Dim I As Long
  Dim Text As String
  Dim Lower As String
  Dim Upper As String
  Dim Total As Long
  Dim T As Long
  Console.Show
  Text = "The Quick Brown Fox jumps over 13 lazy Dogs {at} [noon] ~ Zz_"
  T = GetTickCount()
  For I = 1 To 200000
    Lower = LCase$(Text)
    Upper = UCase$(Text)
    Total = Total + AscW(Mid$(Lower, (I Mod 60) + 1, 1)) + AscW(Mid$(Upper, (I Mod 60) + 1, 1))
  Next I
  T = (GetTickCount() - T)
  Console.WriteLine Lower
  Console.WriteLine Upper
  If (T < 200) Then Console.WriteLine "fast " & CStr(Total) Else Console.WriteLine "slow " & CStr(Total) & " " & T & " ms"
End Sub
