Attribute VB_Name = "HostClock"
' The compiler's clock (VB6 host, Target-Design 5.6): milliseconds since the
' first call, for pass timings and time limits.
Option Explicit

Private Declare Function GetTickCount Lib "kernel32" () As Long

Private Started As Boolean
Private StartTick As Long

' Milliseconds since the first call in this process. GetTickCount wraps
' after 49.7 days and its value is unsigned, so the difference is taken
' modulo 2^32 in Currency, where VB6's Long arithmetic would overflow. A
' difference beyond the Long range (24.8 days) stays at the largest Long.
Public Function Milliseconds() As Long
    Dim Tick As Long
    Dim Elapsed As Currency
    Tick = GetTickCount()
    If Not Started Then
        StartTick = Tick
        Started = True
    End If
    Elapsed = CCur(Tick) - CCur(StartTick)
    If Elapsed < 0 Then Elapsed = Elapsed + 4294967296@
    If Elapsed > 2147483647@ Then Elapsed = 2147483647@
    Milliseconds = CLng(Elapsed)
End Function
