Attribute VB_Name = "Module1"
'A Date as text (CStr, StringFromDate; T41): the date alone, the time alone, both, at the edges (year 100 and
'9999, midnight, a half second that rounds up into the next day, days before 1899-12-30), then a speed part:
'1,000,000 dates with a time.
Option Explicit

Private Declare Function GetTickCount Lib "kernel32" () As Long

Private Sub Show(ByVal Value As Date)
  Console.WriteLine CStr(Value)
End Sub

Sub Main()
  Dim When As Date
  Dim I As Long
  Dim Check As Long
  Dim Ticks As Long
  Dim D As Double

  Console.Show
  Show DateSerial(2026, 12, 17)
  Show DateSerial(2026, 12, 17) + TimeSerial(13, 45, 30)
  Show TimeSerial(13, 45, 30)
  Show TimeSerial(0, 0, 1)
  Show DateSerial(100, 1, 1)
  Show DateSerial(9999, 12, 31) + TimeSerial(23, 59, 59)
  Show DateSerial(1899, 12, 29)
  Show DateSerial(1899, 12, 29) + TimeSerial(6, 0, 0)
  Show DateSerial(2000, 2, 29) + TimeSerial(9, 5, 7)
  D = DateSerial(2026, 12, 17)
  D = D + (86399.5 / 86400)
  When = D
  Show When
  D = DateSerial(2026, 12, 17)
  D = D + (0.4 / 86400)
  When = D
  Show When
  D = DateSerial(9999, 12, 31)
  D = D + (86399.6 / 86400)
  When = D
  Show When
  When = 0
  Show When

  When = DateSerial(2026, 12, 17) + TimeSerial(13, 45, 30)
  Ticks = GetTickCount()
  For I = 1 To 1000000
    Check = (Check + Len(CStr(When)))
  Next I
  Ticks = (GetTickCount() - Ticks)
  If (Ticks < 300) Then
    Console.WriteLine "fast: " & CStr(Check)
  Else
    Console.WriteLine "slow: " & CStr(Check) & " in " & CStr(Ticks) & " ms"
  End If
End Sub
