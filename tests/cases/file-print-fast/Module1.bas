Attribute VB_Name = "Module1"
'Print # to a file, 300,000 lines (T41, 0.0.243): written through a buffer of 512 bytes, as VB6 does, not with one
'write of the system per statement.
Option Explicit

Private Declare Function GetTickCount Lib "kernel32" () As Long

Sub Main()
  Dim I As Long
  Dim Ticks As Long
  Dim Size As LongLong
  Dim LineEnd As LongLong
  Console.Show
  Ticks = GetTickCount()
  Open "fast.txt" For Output As #1
  For I = 1 To 300000
    Print #1, "line of text"; I
  Next I
  Size = LOF(1)
  Close #1
  Ticks = (GetTickCount() - Ticks)
  'The size without the line ends, the same on every system (CR LF on Windows, LF on Linux).
  Open "line-end.txt" For Output As #2
  Print #2,
  LineEnd = LOF(2)
  Close #2
  Size = (Size - (300000 * LineEnd))
  If (Ticks < 600) Then
    Console.WriteLine "fast: " & CStr(Size)
  Else
    Console.WriteLine "slow: " & CStr(Size) & " in " & CStr(Ticks) & " ms"
  End If
End Sub
