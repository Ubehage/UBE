Attribute VB_Name = "Machine"
' The library's Intrinsic procedures (Target-Design 2.5;
' lang-doc\language-details.md section 4): operations the compiler supplies,
' each bound by its UBE_Primitive role.
'
' Brought forward from the library's WholeArithmetic and Machine step
' (compiler\Progress.md) as each step of the compiler needed it (the owner,
' 2026-12-08: "for all future locks like this you may add otherwise later
' features when you need them"): only the roles WholeArithmetic uses so far.
' The others come with that step.
Option Explicit

' The 64 bits of Value moved Count places (0 to 63) toward the high end; bits
' moved past bit 63 are lost and zeros come in.
Public Intrinsic Function ShiftLeft(ByVal Value As LongLong, ByVal Count As Long) As LongLong
Attribute ShiftLeft.UBE_Primitive = "ShiftLeft"
End Function
