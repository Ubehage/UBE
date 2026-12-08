Attribute VB_Name = "WholeArithmetic"
' The library's exact 64-bit whole numbers (Target-Design 5.6), the type that
' SoftFloat and OperatorRules are written on and that the UBE build of the
' compiler uses. The seed has its own module of the same name and public names
' (bootstrap\host\Whole.bas), because VB6 has no 64-bit whole number.
'
' Brought forward from the library's WholeArithmetic step (compiler\Progress.md)
' as each step of the compiler needed it (the owner, 2026-12-08: "for all
' future locks like this you may add otherwise later features when you need
' them"): the type, for the declarations of every program, and the operations
' SoftFloat and OperatorRules call, so that the binder finds every procedure
' they name. The others come with that step.
'
' The module is named WholeArithmetic, not Whole: VB6 refuses a module and a
' type of the same name ("A module is not a valid type").
Option Explicit

' An exact whole number from -2^63 to 2^63 - 1.
Public Type Whole
    Value As LongLong
End Type

Private Const MaxValue As LongLong = 9223372036854775807&&
Private Const MinValue As LongLong = -9223372036854775807&& - 1

' A Whole holding the given Long.
Public Function WholeFromLong(ByVal Value As Long) As Whole
    WholeFromLong.Value = Value
End Function

' Gives the value as a Long; returns False when it does not fit.
Public Function WholeToLong(Value As Whole, Result As Long) As Boolean
    If Value.Value < -2147483647 - 1 Or Value.Value > 2147483647 Then Exit Function
    Result = Value.Value
    WholeToLong = True
End Function

' The 64 bits of the value as upper-case hex digits without leading zeros,
' as Hex$ writes a Long: -1 is "FFFFFFFFFFFFFFFF".
Public Function WholeToHex(Value As Whole) As String
    WholeToHex = Hex$(Value.Value)
End Function

' A + B. Returns False, leaving Result unchanged, when the sum does not fit.
Public Function WholeAdd(A As Whole, B As Whole, Result As Whole) As Boolean
    If B.Value > 0 Then
        If A.Value > MaxValue - B.Value Then Exit Function
    ElseIf A.Value < MinValue - B.Value Then
        Exit Function
    End If
    Result.Value = A.Value + B.Value
    WholeAdd = True
End Function

' A - B. Returns False, leaving Result unchanged, when the difference does
' not fit.
Public Function WholeSubtract(A As Whole, B As Whole, Result As Whole) As Boolean
    If B.Value < 0 Then
        If A.Value > MaxValue + B.Value Then Exit Function
    ElseIf A.Value < MinValue + B.Value Then
        Exit Function
    End If
    Result.Value = A.Value - B.Value
    WholeSubtract = True
End Function

' A * B. Returns False, leaving Result unchanged, when the product does not
' fit: each limit divided by one factor bounds the other.
Public Function WholeMultiply(A As Whole, B As Whole, Result As Whole) As Boolean
    If A.Value > 0 Then
        If B.Value > 0 Then
            If A.Value > MaxValue \ B.Value Then Exit Function
        ElseIf B.Value < MinValue \ A.Value Then
            Exit Function
        End If
    ElseIf A.Value < 0 Then
        If B.Value > 0 Then
            If A.Value < MinValue \ B.Value Then Exit Function
        ElseIf B.Value < 0 Then
            If A.Value < MaxValue \ B.Value Then Exit Function
        End If
    End If
    Result.Value = A.Value * B.Value
    WholeMultiply = True
End Function

' -1 when A < B, 0 when they are equal, 1 when A > B.
Public Function WholeCompare(A As Whole, B As Whole) As Long
    If A.Value < B.Value Then
        WholeCompare = -1
    ElseIf A.Value > B.Value Then
        WholeCompare = 1
    End If
End Function

' The 64 bits of A moved Count places toward the high end; bits moved past
' bit 63 are lost and zeros come in. A Count outside 0 to 63 gives 0.
Public Function WholeShiftLeft(A As Whole, ByVal Count As Long) As Whole
    If Count < 0 Or Count > 63 Then Exit Function
    WholeShiftLeft.Value = Machine.ShiftLeft(A.Value, Count)
End Function
