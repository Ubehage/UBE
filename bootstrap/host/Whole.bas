Attribute VB_Name = "WholeArithmetic"
' The seed's exact 64-bit whole numbers (VB6 host, Target-Design 5.6).
'
' Shared compiler source works on the type Whole only through the procedures
' of this module. The UBE build of the compiler uses the library's Whole
' (Value As LongLong) with the same public names; this file exists because VB6
' has no 64-bit whole number. A Whole holds a Decimal in a Variant, which is
' exact for every 64-bit value (M11). An empty Variant reads as 0, so a
' Whole that was never assigned is 0.
'
' Rules kept here, with their measurements:
' - No Decimal intermediate exceeds Decimal's 96 bits, so VB6 never raises
'   error 6 inside this module. Multiplication works on 32-bit halves.
' - Text is converted digit by digit; CDec and CStr on text follow the
'   regional settings (RB10).
' - VB6's \, Mod and And on a Decimal above Long raise error 6 (M12), so
'   division uses Fix(a / b) with a corrected remainder (M13) and the bit
'   operations work on two 32-bit halves held in Longs.
'
' The module is named WholeArithmetic, not Whole: VB6 refuses a module and a
' type of the same name ("A module is not a valid type").
Option Explicit

' An exact whole number from -2^63 to 2^63 - 1.
Public Type Whole
    Value As Variant
End Type

Private Ready As Boolean
Private Two31 As Variant
Private Two32 As Variant
Private Two63 As Variant
Private Two64 As Variant
Private MaxValue As Variant
Private MinValue As Variant
Private MaxUnsigned As Variant
Private LongMax As Variant
Private LongMin As Variant
Private Ten As Variant
Private Powers(0 To 31) As Long

' Builds the Decimal constants and the table of powers of two once.
Private Sub Prepare()
    Dim Index As Long
    Two32 = CDec(65536) * CDec(65536)
    Two31 = Two32 / CDec(2)
    Two63 = Two32 * Two31
    Two64 = Two32 * Two32
    MaxValue = Two63 - CDec(1)
    MinValue = -Two63
    MaxUnsigned = Two64 - CDec(1)
    LongMax = CDec(2147483647)
    LongMin = -LongMax - CDec(1)
    Ten = CDec(10)
    Powers(0) = 1
    For Index = 1 To 30
        Powers(Index) = Powers(Index - 1) * 2
    Next
    Powers(31) = &H80000000
    Ready = True
End Sub

' The value of a Whole as a Decimal; a Whole never assigned is 0.
Private Function Number(Value As Whole) As Variant
    If IsEmpty(Value.Value) Then
        Number = CDec(0)
    Else
        Number = Value.Value
    End If
End Function

' Tells whether a Decimal lies in the 64-bit range.
Private Function Fits(Value As Variant) As Boolean
    Fits = (Value >= MinValue And Value <= MaxValue)
End Function

' A Whole holding the given Long.
Public Function WholeFromLong(ByVal Value As Long) As Whole
    WholeFromLong.Value = CDec(Value)
End Function

' Reads decimal text with an optional leading "-", or hex text after "&H"
' or octal text after "&O" (either case). Hex and octal give the 64 bits of
' the value, so "&HFFFFFFFFFFFFFFFF" is -1. Returns False, leaving Result
' unchanged, for empty text, any other character, or a value beyond 64 bits.
Public Function WholeFromText(Text As String, Result As Whole) As Boolean
    Dim Radix As Long
    Dim First As Long
    Dim Position As Long
    Dim Digit As Long
    Dim Negative As Boolean
    Dim Value As Variant
    Dim Limit As Variant
    If Not Ready Then Prepare
    Radix = 10
    First = 1
    If Left$(Text, 1) = "&" Then
        Select Case Mid$(Text, 2, 1)
        Case "H", "h"
            Radix = 16
        Case "O", "o"
            Radix = 8
        Case Else
            Exit Function
        End Select
        First = 3
        Limit = MaxUnsigned
    Else
        If Left$(Text, 1) = "-" Then
            Negative = True
            First = 2
        End If
        Limit = Two63
    End If
    If First > Len(Text) Then Exit Function
    Value = CDec(0)
    For Position = First To Len(Text)
        Digit = DigitValue(AscW(Mid$(Text, Position, 1)))
        If Digit < 0 Or Digit >= Radix Then Exit Function
        Value = Value * CDec(Radix) + CDec(Digit)
        If Value > Limit Then Exit Function
    Next
    If Radix = 10 Then
        If Negative Then
            Value = -Value
        ElseIf Value > MaxValue Then
            Exit Function
        End If
    ElseIf Value > MaxValue Then
        Value = Value - Two64
    End If
    Result.Value = Value
    WholeFromText = True
End Function

' The value of a digit character in any radix up to 16, or -1.
Private Function DigitValue(ByVal Code As Long) As Long
    Select Case Code
    Case 48 To 57
        DigitValue = Code - 48
    Case 65 To 70
        DigitValue = Code - 55
    Case 97 To 102
        DigitValue = Code - 87
    Case Else
        DigitValue = -1
    End Select
End Function

' Gives the value as a Long; returns False when it does not fit.
Public Function WholeToLong(Value As Whole, Result As Long) As Boolean
    Dim X As Variant
    If Not Ready Then Prepare
    X = Number(Value)
    If X < LongMin Or X > LongMax Then Exit Function
    Result = CLng(X)
    WholeToLong = True
End Function

' The value as decimal text, with "-" before a negative value.
Public Function WholeToText(Value As Whole) As String
    Dim X As Variant
    Dim Quotient As Variant
    Dim Buffer As String
    Dim Position As Long
    Dim Negative As Boolean
    If Not Ready Then Prepare
    X = Number(Value)
    If X < 0 Then
        Negative = True
        X = -X
    End If
    Buffer = Space$(20)
    Position = 20
    Do
        Quotient = Fix(X / Ten)
        Mid$(Buffer, Position, 1) = ChrW$(48 + CLng(X - Quotient * Ten))
        Position = Position - 1
        X = Quotient
    Loop While X > 0
    If Negative Then
        WholeToText = "-" & Mid$(Buffer, Position + 1)
    Else
        WholeToText = Mid$(Buffer, Position + 1)
    End If
End Function

' The 64 bits of the value as upper-case hex digits without leading zeros,
' as Hex$ writes a Long: -1 is "FFFFFFFFFFFFFFFF".
Public Function WholeToHex(Value As Whole) As String
    Dim High As Long
    Dim Low As Long
    If Not Ready Then Prepare
    SplitHalves Number(Value), High, Low
    If High = 0 Then
        WholeToHex = Hex$(Low)
    Else
        WholeToHex = Hex$(High) & Right$("0000000" & Hex$(Low), 8)
    End If
End Function

' A + B. Returns False, leaving Result unchanged, when the sum does not fit.
Public Function WholeAdd(A As Whole, B As Whole, Result As Whole) As Boolean
    Dim Sum As Variant
    If Not Ready Then Prepare
    Sum = Number(A) + Number(B)
    If Not Fits(Sum) Then Exit Function
    Result.Value = Sum
    WholeAdd = True
End Function

' A - B. Returns False, leaving Result unchanged, when the difference does
' not fit.
Public Function WholeSubtract(A As Whole, B As Whole, Result As Whole) As Boolean
    Dim Difference As Variant
    If Not Ready Then Prepare
    Difference = Number(A) - Number(B)
    If Not Fits(Difference) Then Exit Function
    Result.Value = Difference
    WholeSubtract = True
End Function

' A * B. Returns False, leaving Result unchanged, when the product does not
' fit. The magnitudes are split into 32-bit halves, so that no Decimal
' intermediate passes 2^65; a product of two whole 64-bit values would reach
' 2^126, beyond Decimal's 96 bits.
Public Function WholeMultiply(A As Whole, B As Whole, Result As Whole) As Boolean
    Dim X As Variant
    Dim Y As Variant
    Dim XHigh As Variant
    Dim XLow As Variant
    Dim YHigh As Variant
    Dim YLow As Variant
    Dim Cross As Variant
    Dim Product As Variant
    Dim Negative As Boolean
    If Not Ready Then Prepare
    X = Number(A)
    Y = Number(B)
    If X = 0 Or Y = 0 Then
        Result.Value = CDec(0)
        WholeMultiply = True
        Exit Function
    End If
    Negative = ((X < 0) <> (Y < 0))
    X = Abs(X)
    Y = Abs(Y)
    XHigh = Fix(X / Two32)
    XLow = X - XHigh * Two32
    YHigh = Fix(Y / Two32)
    YLow = Y - YHigh * Two32
    ' Both high halves non-zero: the product is at least 2^64.
    If XHigh > 0 And YHigh > 0 Then Exit Function
    ' One of the two terms is zero, so Cross is below 2^63.
    Cross = XHigh * YLow + XLow * YHigh
    If Cross >= Two32 Then Exit Function
    Product = Cross * Two32 + XLow * YLow
    If Negative Then Product = -Product
    If Not Fits(Product) Then Exit Function
    Result.Value = Product
    WholeMultiply = True
End Function

' Works out the quotient truncated toward zero and the remainder, which has
' the sign of the dividend, as VB6's \ and Mod do. Returns False when the
' divisor is 0. Fix(X / Y) is exact for 64-bit operands (M13); the two loops
' correct it should Decimal's rounding of the fraction ever reach a whole
' number, and each runs at most once.
Private Function DivideParts(X As Variant, Y As Variant, Quotient As Variant, Remainder As Variant) As Boolean
    Dim Step As Variant
    If Y = 0 Then Exit Function
    Quotient = Fix(X / Y)
    Remainder = X - Quotient * Y
    If (X >= 0) = (Y > 0) Then Step = CDec(1) Else Step = CDec(-1)
    Do While (X >= 0 And Remainder < 0) Or (X < 0 And Remainder > 0)
        Quotient = Quotient - Step
        Remainder = X - Quotient * Y
    Loop
    Do While Abs(Remainder) >= Abs(Y)
        Quotient = Quotient + Step
        Remainder = X - Quotient * Y
    Loop
    DivideParts = True
End Function

' A \ B, truncated toward zero. Returns False, leaving Result unchanged, when
' B is 0 or the quotient does not fit (-2^63 \ -1). The caller tells the two
' apart by testing B.
Public Function WholeDivide(A As Whole, B As Whole, Result As Whole) As Boolean
    Dim Quotient As Variant
    Dim Remainder As Variant
    If Not Ready Then Prepare
    If Not DivideParts(Number(A), Number(B), Quotient, Remainder) Then Exit Function
    If Not Fits(Quotient) Then Exit Function
    Result.Value = Quotient
    WholeDivide = True
End Function

' A Mod B, with the sign of A, as VB6 works it out. Returns False, leaving
' Result unchanged, when B is 0, and for -2^63 Mod -1, where VB6's own Mod
' fails with error 6 because the quotient overflows.
Public Function WholeModulo(A As Whole, B As Whole, Result As Whole) As Boolean
    Dim Quotient As Variant
    Dim Remainder As Variant
    If Not Ready Then Prepare
    If Not DivideParts(Number(A), Number(B), Quotient, Remainder) Then Exit Function
    If Not Fits(Quotient) Then Exit Function
    Result.Value = Remainder
    WholeModulo = True
End Function

' -A. Returns False, leaving Result unchanged, for -2^63.
Public Function WholeNegate(A As Whole, Result As Whole) As Boolean
    Dim Value As Variant
    If Not Ready Then Prepare
    Value = -Number(A)
    If Not Fits(Value) Then Exit Function
    Result.Value = Value
    WholeNegate = True
End Function

' -1 when A < B, 0 when they are equal, 1 when A > B.
Public Function WholeCompare(A As Whole, B As Whole) As Long
    Dim X As Variant
    Dim Y As Variant
    X = Number(A)
    Y = Number(B)
    If X < Y Then
        WholeCompare = -1
    ElseIf X > Y Then
        WholeCompare = 1
    End If
End Function

' The bitwise And of the 64 bits of A and B.
Public Function WholeAnd(A As Whole, B As Whole) As Whole
    Dim AHigh As Long, ALow As Long, BHigh As Long, BLow As Long
    If Not Ready Then Prepare
    SplitHalves Number(A), AHigh, ALow
    SplitHalves Number(B), BHigh, BLow
    WholeAnd.Value = JoinHalves(AHigh And BHigh, ALow And BLow)
End Function

' The bitwise Or of the 64 bits of A and B.
Public Function WholeOr(A As Whole, B As Whole) As Whole
    Dim AHigh As Long, ALow As Long, BHigh As Long, BLow As Long
    If Not Ready Then Prepare
    SplitHalves Number(A), AHigh, ALow
    SplitHalves Number(B), BHigh, BLow
    WholeOr.Value = JoinHalves(AHigh Or BHigh, ALow Or BLow)
End Function

' The bitwise Xor of the 64 bits of A and B.
Public Function WholeXor(A As Whole, B As Whole) As Whole
    Dim AHigh As Long, ALow As Long, BHigh As Long, BLow As Long
    If Not Ready Then Prepare
    SplitHalves Number(A), AHigh, ALow
    SplitHalves Number(B), BHigh, BLow
    WholeXor.Value = JoinHalves(AHigh Xor BHigh, ALow Xor BLow)
End Function

' The 64 bits of A inverted.
Public Function WholeNot(A As Whole) As Whole
    Dim High As Long, Low As Long
    If Not Ready Then Prepare
    SplitHalves Number(A), High, Low
    WholeNot.Value = JoinHalves(Not High, Not Low)
End Function

' The 64 bits of A moved Count places toward the high end; bits moved past
' bit 63 are lost and zeros come in. A Count outside 0 to 63 gives 0.
Public Function WholeShiftLeft(A As Whole, ByVal Count As Long) As Whole
    Dim High As Long, Low As Long
    If Not Ready Then Prepare
    If Count < 0 Or Count > 63 Then
        WholeShiftLeft.Value = CDec(0)
        Exit Function
    End If
    SplitHalves Number(A), High, Low
    If Count >= 32 Then
        High = LongShiftLeft(Low, Count - 32)
        Low = 0
    ElseIf Count > 0 Then
        High = LongShiftLeft(High, Count) Or LongShiftRight(Low, 32 - Count)
        Low = LongShiftLeft(Low, Count)
    End If
    WholeShiftLeft.Value = JoinHalves(High, Low)
End Function

' The 64 bits of A moved Count places toward the low end, with zeros coming
' in at the top (a logical shift, as the bit work on floating-point values
' needs). A Count outside 0 to 63 gives 0.
Public Function WholeShiftRight(A As Whole, ByVal Count As Long) As Whole
    Dim High As Long, Low As Long
    If Not Ready Then Prepare
    If Count < 0 Or Count > 63 Then
        WholeShiftRight.Value = CDec(0)
        Exit Function
    End If
    SplitHalves Number(A), High, Low
    If Count >= 32 Then
        Low = LongShiftRight(High, Count - 32)
        High = 0
    ElseIf Count > 0 Then
        Low = LongShiftRight(Low, Count) Or LongShiftLeft(High, 32 - Count)
        High = LongShiftRight(High, Count)
    End If
    WholeShiftRight.Value = JoinHalves(High, Low)
End Function

' Splits a value into the bit patterns of its high and low 32 bits.
Private Sub SplitHalves(Value As Variant, High As Long, Low As Long)
    Dim Bits As Variant
    Dim HighPart As Variant
    Bits = Value
    If Bits < 0 Then Bits = Bits + Two64
    HighPart = Fix(Bits / Two32)
    High = HalfToLong(HighPart)
    Low = HalfToLong(Bits - HighPart * Two32)
End Sub

' The Long with the same 32 bits as a Decimal from 0 to 2^32 - 1.
Private Function HalfToLong(Half As Variant) As Long
    If Half >= Two31 Then
        HalfToLong = CLng(Half - Two32)
    Else
        HalfToLong = CLng(Half)
    End If
End Function

' The value from 0 to 2^32 - 1 of a Long's 32 bits, as a Decimal.
Private Function LongToHalf(ByVal Bits As Long) As Variant
    If Bits < 0 Then
        LongToHalf = CDec(Bits) + Two32
    Else
        LongToHalf = CDec(Bits)
    End If
End Function

' The signed 64-bit value whose high and low 32 bits are given.
Private Function JoinHalves(ByVal High As Long, ByVal Low As Long) As Variant
    Dim Bits As Variant
    Bits = LongToHalf(High) * Two32 + LongToHalf(Low)
    If Bits > MaxValue Then Bits = Bits - Two64
    JoinHalves = Bits
End Function

' A Long's 32 bits moved Count (0 to 31) places up, without VB6's overflow
' check: the bits that stay below the sign bit are multiplied, and the bit
' that lands on the sign bit is set separately.
Private Function LongShiftLeft(ByVal Bits As Long, ByVal Count As Long) As Long
    Dim Shifted As Long
    If Count = 0 Then
        LongShiftLeft = Bits
        Exit Function
    End If
    Shifted = (Bits And (Powers(31 - Count) - 1)) * Powers(Count)
    If (Bits And Powers(31 - Count)) <> 0 Then Shifted = Shifted Or &H80000000
    LongShiftLeft = Shifted
End Function

' A Long's 32 bits moved Count (0 to 31) places down, zeros coming in at the
' top. VB6's \ keeps the sign, so the sign bit is cleared first and put back
' at its new place.
Private Function LongShiftRight(ByVal Bits As Long, ByVal Count As Long) As Long
    If Count = 0 Then
        LongShiftRight = Bits
    ElseIf Count = 31 Then
        If Bits < 0 Then LongShiftRight = 1
    ElseIf Bits >= 0 Then
        LongShiftRight = Bits \ Powers(Count)
    Else
        LongShiftRight = ((Bits And &H7FFFFFFF) \ Powers(Count)) Or Powers(31 - Count)
    End If
End Function
