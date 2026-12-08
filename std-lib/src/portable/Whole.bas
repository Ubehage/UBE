Attribute VB_Name = "WholeArithmetic"
' The library's exact 64-bit whole numbers (Target-Design 5.6), the type that
' SoftFloat and OperatorRules are written on and that the UBE build of the
' compiler uses. The seed has its own module of the same name and public names
' (bootstrap\host\Whole.bas), because VB6 has no 64-bit whole number.
'
' Only the type is here so far: the declarations of every program need it
' (the owner, 2026-12-08: "for all future locks like this you may add otherwise
' later features when you need them"). Its operations, each one or two lines,
' come with the library's WholeArithmetic step (compiler\Progress.md).
'
' The module is named WholeArithmetic, not Whole: VB6 refuses a module and a
' type of the same name ("A module is not a valid type").
Option Explicit

' An exact whole number from -2^63 to 2^63 - 1.
Public Type Whole
    Value As LongLong
End Type
