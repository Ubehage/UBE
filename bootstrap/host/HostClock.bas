Attribute VB_Name = "HostClock"
' A millisecond clock for the VB6 host.
Option Explicit

Private Declare Function GetTickCount Lib "kernel32" () As Long

Private Started As Double
Private StartRead As Boolean

' Milliseconds since the compiler first asked. GetTickCount's count wraps
' around, so it is read as an unsigned number.
Public Function Milliseconds() As Long
    Dim Now As Double
    Dim Elapsed As Double
    Now = CDbl(GetTickCount())
    If Now < 0# Then Now = Now + 4294967296#
    If Not StartRead Then
        Started = Now
        StartRead = True
    End If
    Elapsed = Now - Started
    If Elapsed < 0# Then Elapsed = Elapsed + 4294967296#
    If Elapsed > 2147483647# Then Elapsed = 2147483647#
    Milliseconds = CLng(Elapsed)
End Function
