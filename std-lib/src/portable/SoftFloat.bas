Attribute VB_Name = "SoftFloat"
' IEEE 754 Single and Double arithmetic and conversions in software (Target-Design 6.9),
' giving the bits SSE2 gives: every result is rounded once, correctly, to the nearest
' value with ties to even; subnormals are kept (no flush to zero, no denormals-are-zero).
' The constant folder works floating-point constants out with this module, so a constant
' has the same bits as the same expression worked out at run time.
'
' A Double travels as its 64 bits in a Whole. A Single travels as its 32 bits in the low
' half of a Whole, as a value from 0 to 2^32 - 1. A NaN operand propagates as SSE2
' propagates it: the first operand's NaN if it is one, else the second's, made quiet; an
' invalid operation (infinity minus infinity, zero times infinity, 0 / 0) gives the default
' NaN (negative, quiet, no payload).
'
' VB6's run-time errors are results, never raised. Each operation returns a FloatStatus:
' error 6 for a result that is not a finite number, error 11 for a non-zero number divided
' by zero, error 5 for ^ outside its domain and for a Decimal record that is no Decimal; a
' Single result beyond the largest Single is worked out again as a Double and reported as
' FloatWidened (language-spec 3.11). The result bits are always set as SSE2 would set them,
' so a caller can show them.
'
' Inside, a value is unpacked into a FloatParts record: a sign, a 53-bit significand in two
' Longs and the power of two of its lowest bit (a Single's 24 bits are moved to the top).
' Exact intermediate results are whole numbers held in arrays of 15-bit limbs, so that no
' product or carry leaves the Long range, and are rounded by RoundExact alone.
'
' Shared source: this module keeps to the profile of Target-Design 5.7. It reaches a Whole
' only through the interface of Target-Design 5.6, holds no state and raises no error.
Option Explicit

' What an operation reports, as VB6's error numbers where VB6 raises one.
Public Enum FloatStatus
    FloatOk = 0
    ' A Single result beyond the largest Single: the result holds the Double result.
    FloatWidened = 1
    ' ^ with a negative base and a fractional exponent, or 0 to a negative power; a
    ' DecimalValue that is no Decimal.
    FloatInvalidCall = 5
    ' The result is not a finite number (or does not fit the kind converted to).
    FloatOverflow = 6
    ' A non-zero number divided by zero.
    FloatDivisionByZero = 11
    ' Text that is not a number.
    FloatTypeMismatch = 13
End Enum

' The order of two values; FloatUnordered when either is a NaN.
Public Enum FloatOrder
    FloatLess = -1
    FloatEqual = 0
    FloatGreater = 1
    FloatUnordered = 2
End Enum

' A Decimal value: a 96-bit whole number divided by 10 to the power Places.
Public Type DecimalValue
    ' Bits 95 to 64 of the whole number, from 0 to 2^32 - 1.
    High As Whole
    ' Bits 63 to 0, as the 64 bits of a Whole.
    Low As Whole
    ' From 0 to 28.
    Places As Long
    Negative As Boolean
End Type

' The formats a result is rounded to.
Private Const FormatDouble As Long = 0
Private Const FormatSingle As Long = 1

' The kinds of value a FloatParts holds.
Private Const PartsZero As Long = 0
Private Const PartsFinite As Long = 1
Private Const PartsInfinity As Long = 2
Private Const PartsNaN As Long = 3

' The operations of OperationResult.
Private Const OperationAdd As Long = 1
Private Const OperationSubtract As Long = 2
Private Const OperationMultiply As Long = 3
Private Const OperationDivide As Long = 4

Private Const LimbBits As Long = 15
Private Const LimbBase As Long = 32768
Private Const LimbMask As Long = 32767
Private Const Two22 As Long = 4194304
Private Const Two23 As Long = 8388608
Private Const Two29 As Long = 536870912
Private Const Two30 As Long = 1073741824
' Bit 51 of a Double's fraction (the quiet bit of a NaN), as it lies in FloatParts.High.
Private Const QuietBit As Long = 2097152

' Digits a whole power of 10 is built from, and the largest count of significant digits a
' decimal text keeps (enough to round any Double or Single correctly).
Private Const KeptDigits As Long = 800

' The power ^ (Target-Design 6.9): terms of the series for the logarithm and the
' exponential, how often the exponential's argument is halved, and the bound beyond which
' a result's binary exponent is certain to overflow or to round to 0.
Private Const LogTerms As Long = 22
Private Const ExpTerms As Long = 11
Private Const ExpHalvings As Long = 8
Private Const ExponentBound As Long = 4096

' An unpacked value. Finite: (-1)^Negative * (High * 2^30 + Low) * 2^Exponent, the
' significand with 53 bits (2^22 <= High < 2^23), also for subnormals. NaN: High and Low
' hold the 52-bit fraction.
Private Type FloatParts
    Kind As Long
    Negative As Boolean
    Exponent As Long
    High As Long
    Low As Long
End Type

' A value as the unrounded sum of two Doubles, High holding the rounded sum.
Private Type DoubleDouble
    High As FloatParts
    Low As FloatParts
End Type

' ---------------------------------------------------------------------------------------
' Double operations
' ---------------------------------------------------------------------------------------

' A + B for Doubles.
Public Function DoubleAdd(A As Whole, B As Whole, Result As Whole) As FloatStatus
    DoubleAdd = DoubleOperation(A, B, OperationAdd, Result)
End Function

' A - B for Doubles.
Public Function DoubleSubtract(A As Whole, B As Whole, Result As Whole) As FloatStatus
    DoubleSubtract = DoubleOperation(A, B, OperationSubtract, Result)
End Function

' A * B for Doubles.
Public Function DoubleMultiply(A As Whole, B As Whole, Result As Whole) As FloatStatus
    DoubleMultiply = DoubleOperation(A, B, OperationMultiply, Result)
End Function

' A / B for Doubles: error 11 for a non-zero number divided by zero, error 6 for 0 / 0.
Public Function DoubleDivide(A As Whole, B As Whole, Result As Whole) As FloatStatus
    DoubleDivide = DoubleOperation(A, B, OperationDivide, Result)
End Function

' -A for a Double: only the sign bit changes, also of a NaN.
Public Function DoubleNegate(A As Whole) As Whole
    Dim X As FloatParts
    UnpackDouble A, X
    X.Negative = Not X.Negative
    DoubleNegate = PackDouble(X)
End Function

' The order of two Doubles; -0 equals +0.
Public Function DoubleCompare(A As Whole, B As Whole) As FloatOrder
    Dim X As FloatParts
    Dim Y As FloatParts
    UnpackDouble A, X
    UnpackDouble B, Y
    DoubleCompare = PartsCompare(X, Y)
End Function

' Unpacks two Doubles, works out one operation and packs the result with its status.
Private Function DoubleOperation(A As Whole, B As Whole, ByVal Operation As Long, Result As Whole) As FloatStatus
    Dim X As FloatParts
    Dim Y As FloatParts
    Dim R As FloatParts
    UnpackDouble A, X
    UnpackDouble B, Y
    OperationResult X, Y, Operation, FormatDouble, R
    Result = PackDouble(R)
    DoubleOperation = OperationStatus(X, Y, R, Operation)
End Function

' ---------------------------------------------------------------------------------------
' Single operations
' ---------------------------------------------------------------------------------------

' A + B for Singles; beyond the largest Single the sum is a Double (FloatWidened).
Public Function SingleAdd(A As Whole, B As Whole, Result As Whole) As FloatStatus
    SingleAdd = SingleOperation(A, B, OperationAdd, Result)
End Function

' A - B for Singles; beyond the largest Single the difference is a Double (FloatWidened).
Public Function SingleSubtract(A As Whole, B As Whole, Result As Whole) As FloatStatus
    SingleSubtract = SingleOperation(A, B, OperationSubtract, Result)
End Function

' A * B for Singles; beyond the largest Single the product is a Double (FloatWidened).
Public Function SingleMultiply(A As Whole, B As Whole, Result As Whole) As FloatStatus
    SingleMultiply = SingleOperation(A, B, OperationMultiply, Result)
End Function

' A / B for Singles; beyond the largest Single the quotient is a Double (FloatWidened).
Public Function SingleDivide(A As Whole, B As Whole, Result As Whole) As FloatStatus
    SingleDivide = SingleOperation(A, B, OperationDivide, Result)
End Function

' -A for a Single: only the sign bit changes, also of a NaN.
Public Function SingleNegate(A As Whole) As Whole
    Dim X As FloatParts
    UnpackSingle A, X
    X.Negative = Not X.Negative
    SingleNegate = PackSingle(X)
End Function

' The order of two Singles; -0 equals +0.
Public Function SingleCompare(A As Whole, B As Whole) As FloatOrder
    Dim X As FloatParts
    Dim Y As FloatParts
    UnpackSingle A, X
    UnpackSingle B, Y
    SingleCompare = PartsCompare(X, Y)
End Function

' Unpacks two Singles and works out one operation. A result that overflows the Single
' range from finite operands is worked out again from the same operands as a Double
' (language-spec 3.11): the result then holds the Double and the status is FloatWidened.
Private Function SingleOperation(A As Whole, B As Whole, ByVal Operation As Long, Result As Whole) As FloatStatus
    Dim X As FloatParts
    Dim Y As FloatParts
    Dim R As FloatParts
    Dim Status As FloatStatus
    UnpackSingle A, X
    UnpackSingle B, Y
    OperationResult X, Y, Operation, FormatSingle, R
    Status = OperationStatus(X, Y, R, Operation)
    If Status = FloatOverflow And R.Kind = PartsInfinity And X.Kind <= PartsFinite And Y.Kind <= PartsFinite Then
        OperationResult X, Y, Operation, FormatDouble, R
        Result = PackDouble(R)
        If R.Kind = PartsFinite Then
            SingleOperation = FloatWidened
        Else
            SingleOperation = FloatOverflow
        End If
        Exit Function
    End If
    Result = PackSingle(R)
    SingleOperation = Status
End Function

' Works out one of the four operations, rounded to the format.
Private Sub OperationResult(X As FloatParts, Y As FloatParts, ByVal Operation As Long, ByVal Target As Long, Result As FloatParts)
    Select Case Operation
    Case OperationAdd
        PartsAdd X, Y, False, Target, Result
    Case OperationSubtract
        PartsAdd X, Y, True, Target, Result
    Case OperationMultiply
        PartsMultiply X, Y, Target, Result
    Case Else
        PartsDivide X, Y, Target, Result
    End Select
End Sub

' VB6's error for an operation's result: 11 for a non-zero, non-NaN number divided by zero,
' 6 for any other result that is not a finite number.
Private Function OperationStatus(X As FloatParts, Y As FloatParts, R As FloatParts, ByVal Operation As Long) As FloatStatus
    If Operation = OperationDivide And Y.Kind = PartsZero Then
        If X.Kind <> PartsZero And X.Kind <> PartsNaN Then
            OperationStatus = FloatDivisionByZero
            Exit Function
        End If
    End If
    If R.Kind = PartsNaN Or R.Kind = PartsInfinity Then OperationStatus = FloatOverflow
End Function

' ---------------------------------------------------------------------------------------
' Conversions between the floating-point kinds and whole numbers
' ---------------------------------------------------------------------------------------

' A Single as a Double: exact; a NaN is made quiet and keeps its payload (cvtss2sd).
Public Function SingleToDouble(A As Whole) As Whole
    Dim X As FloatParts
    UnpackSingle A, X
    If X.Kind = PartsNaN Then X.High = X.High Or QuietBit
    SingleToDouble = PackDouble(X)
End Function

' A Double rounded to a Single (cvtsd2ss). Error 6 when it rounds beyond the largest
' Single (NUMBERS.md N4: from 2^128 - 2^103 up) and for a NaN or an infinity.
Public Function DoubleToSingle(A As Whole, Result As Whole) As FloatStatus
    Dim X As FloatParts
    Dim R As FloatParts
    UnpackDouble A, X
    If X.Kind = PartsFinite Then
        RoundParts X, FormatSingle, R
    Else
        R = X
        If R.Kind = PartsNaN Then R.High = R.High Or QuietBit
    End If
    Result = PackSingle(R)
    If R.Kind = PartsInfinity Or R.Kind = PartsNaN Then DoubleToSingle = FloatOverflow
End Function

' A 64-bit whole number as the nearest Double.
Public Function WholeToDouble(Value As Whole) As Whole
    Dim R As FloatParts
    WholeToParts Value, FormatDouble, R
    WholeToDouble = PackDouble(R)
End Function

' A 64-bit whole number as the nearest Single, rounded once.
Public Function WholeToSingle(Value As Whole) As Whole
    Dim R As FloatParts
    WholeToParts Value, FormatSingle, R
    WholeToSingle = PackSingle(R)
End Function

' A 128-bit whole number (High signed, Low the low 64 bits) as the nearest Double.
Public Function WholePairToDouble(High As Whole, Low As Whole) As Whole
    Dim R As FloatParts
    PairToParts High, Low, FormatDouble, R
    WholePairToDouble = PackDouble(R)
End Function

' A 128-bit whole number (High signed, Low the low 64 bits) as the nearest Single.
Public Function WholePairToSingle(High As Whole, Low As Whole) As Whole
    Dim R As FloatParts
    PairToParts High, Low, FormatSingle, R
    WholePairToSingle = PackSingle(R)
End Function

' A Double rounded to a whole number, ties to even (VB6's rule for \, Mod and the logical
' operators), as a 64-bit Whole. Error 6 beyond 64 bits and for a NaN or an infinity.
Public Function DoubleToWhole(Value As Whole, Result As Whole) As FloatStatus
    Dim X As FloatParts
    UnpackDouble Value, X
    DoubleToWhole = PartsToWhole(X, Result)
End Function

' A Single rounded to a whole number, ties to even, as a 64-bit Whole. Error 6 beyond 64
' bits and for a NaN or an infinity.
Public Function SingleToWhole(Value As Whole, Result As Whole) As FloatStatus
    Dim X As FloatParts
    UnpackSingle Value, X
    SingleToWhole = PartsToWhole(X, Result)
End Function

' A Double rounded to a whole number, ties to even, as 128 bits: High signed, Low the low
' 64 bits (Target-Design 6.10). Error 6 beyond 128 bits and for a NaN or an infinity.
Public Function DoubleToWholePair(Value As Whole, High As Whole, Low As Whole) As FloatStatus
    Dim X As FloatParts
    UnpackDouble Value, X
    DoubleToWholePair = PartsToPair(X, High, Low)
End Function

' A Single rounded to a whole number, ties to even, as 128 bits. Error 6 for a NaN, an
' infinity, and beyond 128 bits: from 2^127 up (7F000000) and below -2^127. VB6's \ and Mod
' on such a Single go through SingleToDouble, which is exact, and DoubleWholeDivide or
' DoubleWholeModulo (Target-Design 6.10).
Public Function SingleToWholePair(Value As Whole, High As Whole, Low As Whole) As FloatStatus
    Dim X As FloatParts
    UnpackSingle Value, X
    SingleToWholePair = PartsToPair(X, High, Low)
End Function

' VB6's \ on two Doubles of any size (language-spec 3.11): both are rounded to whole
' numbers, ties to even; the exact quotient is cut towards zero, then rounded to the
' nearest Double. Error 11 when B rounds to 0, error 6 for a NaN or an infinity.
Public Function DoubleWholeDivide(A As Whole, B As Whole, Result As Whole) As FloatStatus
    DoubleWholeDivide = WholeDivision(A, B, False, Result)
End Function

' VB6's Mod on two Doubles of any size (language-spec 3.11): both are rounded to whole
' numbers, ties to even; the exact remainder has the sign of A and is always a Double.
' Error 11 when B rounds to 0, error 6 for a NaN or an infinity.
Public Function DoubleWholeModulo(A As Whole, B As Whole, Result As Whole) As FloatStatus
    DoubleWholeModulo = WholeDivision(A, B, True, Result)
End Function

' A Double as a Currency (the 64-bit whole number of ten-thousandths): the exact value
' times 10,000 rounded to a whole number, ties to even. Error 6 beyond 64 bits and for a
' NaN or an infinity.
Public Function DoubleToCurrency(Value As Whole, Result As Whole) As FloatStatus
    Dim X As FloatParts
    Dim Limbs() As Long
    Dim Count As Long
    Dim Rounded() As Long
    Dim RoundedCount As Long
    UnpackDouble Value, X
    If X.Kind = PartsNaN Or X.Kind = PartsInfinity Then
        DoubleToCurrency = FloatOverflow
        Exit Function
    End If
    If X.Kind = PartsZero Then
        Result = WholeFromLong(0)
        Exit Function
    End If
    ReDim Limbs(0 To 8)
    Count = SignificandLimbs(X, 0, Limbs)
    BigMultiplyAdd Limbs, Count, 10000, 0
    RoundLimbsToInteger Limbs, Count, X.Exponent, Rounded, RoundedCount
    If Not LimbsToWhole(Rounded, RoundedCount, X.Negative, Result) Then DoubleToCurrency = FloatOverflow
End Function

' A Currency (the 64-bit whole number of ten-thousandths) as a Double: the whole number
' rounded to a Double, then divided by 10,000 (two roundings, as cvtsi2sd and divsd give).
Public Function CurrencyToDouble(Value As Whole) As Whole
    Dim X As FloatParts
    Dim TenThousand As FloatParts
    Dim R As FloatParts
    WholeToParts Value, FormatDouble, X
    PartsFromHex "40C3880000000000", TenThousand
    PartsDivide X, TenThousand, FormatDouble, R
    CurrencyToDouble = PackDouble(R)
End Function

' A Double as a Date: the same bits, error 6 outside VB6's range of dates (years 100 to
' 9999: from more than -657435 to less than 2958466 days).
Public Function DoubleToDate(Value As Whole, Result As Whole) As FloatStatus
    Dim X As FloatParts
    Dim Bound As FloatParts
    UnpackDouble Value, X
    If X.Kind = PartsNaN Or X.Kind = PartsInfinity Then
        DoubleToDate = FloatOverflow
        Exit Function
    End If
    PartsFromHex "C124103600000000", Bound
    If PartsCompare(X, Bound) <> FloatGreater Then
        DoubleToDate = FloatOverflow
        Exit Function
    End If
    PartsFromHex "4146924100000000", Bound
    If PartsCompare(X, Bound) <> FloatLess Then
        DoubleToDate = FloatOverflow
        Exit Function
    End If
    Result = Value
End Function

' The exact value of a Decimal rounded once to the nearest Double. Error 5 (and 0) when
' Value is no Decimal: Places outside 0 to 28 or High beyond 32 bits.
Public Function DecimalToDouble(Value As DecimalValue, Result As Whole) As FloatStatus
    Dim R As FloatParts
    DecimalToDouble = DecimalToParts(Value, FormatDouble, R)
    Result = PackDouble(R)
End Function

' The exact value of a Decimal rounded once to the nearest Single. Error 5 (and 0) when
' Value is no Decimal: Places outside 0 to 28 or High beyond 32 bits.
Public Function DecimalToSingle(Value As DecimalValue, Result As Whole) As FloatStatus
    Dim R As FloatParts
    DecimalToSingle = DecimalToParts(Value, FormatSingle, R)
    Result = PackSingle(R)
End Function

' A Double as a Decimal: its exact value rounded to 15 significant digits, then to at most
' 28 decimal places, ties to even each time, with the smallest scale that holds it. Error
' 6 when it needs more than 96 bits and for a NaN or an infinity.
Public Function DoubleToDecimal(Value As Whole, Result As DecimalValue) As FloatStatus
    Dim X As FloatParts
    UnpackDouble Value, X
    DoubleToDecimal = PartsToDecimal(X, 15, Result)
End Function

' A Single as a Decimal: its exact value rounded to 7 significant digits, then to at most
' 28 decimal places, ties to even each time. Error 6 for a NaN or an infinity.
Public Function SingleToDecimal(Value As Whole, Result As DecimalValue) As FloatStatus
    Dim X As FloatParts
    UnpackSingle Value, X
    SingleToDecimal = PartsToDecimal(X, 7, Result)
End Function

' ---------------------------------------------------------------------------------------
' Decimal text
' ---------------------------------------------------------------------------------------

' Decimal text as the nearest Double (a literal: digits with an optional point, then an
' optional exponent after E or D, an optional sign before all). Error 13 for other text,
' error 6 when it rounds beyond the largest Double.
Public Function TextToDouble(Text As String, Result As Whole) As FloatStatus
    Dim R As FloatParts
    TextToDouble = TextToParts(Text, FormatDouble, R)
    Result = PackDouble(R)
End Function

' Decimal text as the nearest Single, rounded once. Error 13 for text that is not a number,
' error 6 when it rounds beyond the largest Single.
Public Function TextToSingle(Text As String, Result As Whole) As FloatStatus
    Dim R As FloatParts
    TextToSingle = TextToParts(Text, FormatSingle, R)
    Result = PackSingle(R)
End Function

' A Double as decimal text in CStr's form (VarBstrFromR8): Digits significant digits (15
' for CStr), rounded half up from the exact value, DecimalSign between the whole and the
' fraction, and the exponent form (1E+20, 1,5E-07) where the plain form would need more
' than Digits whole digits or more than Digits decimal places. A negative zero is "0", as
' VB6 writes it.
Public Function DoubleToText(Value As Whole, ByVal Digits As Long, DecimalSign As String) As String
    Dim X As FloatParts
    UnpackDouble Value, X
    DoubleToText = PartsToText(X, Digits, DecimalSign)
End Function

' A Single as decimal text in CStr's form (VarBstrFromR4): as DoubleToText, with 7
' significant digits for CStr. A NaN is shown as the Double it converts to.
Public Function SingleToText(Value As Whole, ByVal Digits As Long, DecimalSign As String) As String
    Dim X As FloatParts
    UnpackSingle Value, X
    If X.Kind = PartsNaN Then X.High = X.High Or QuietBit
    SingleToText = PartsToText(X, Digits, DecimalSign)
End Function

' ---------------------------------------------------------------------------------------
' Packing and unpacking
' ---------------------------------------------------------------------------------------

' Splits up to 16 hex digits (WholeToHex's text, or a constant) into four 16-bit pieces,
' Pieces(First) the lowest.
Private Sub HexToPieces(Text As String, Pieces() As Long, ByVal First As Long)
    Dim Padded As String
    Dim Position As Long
    Dim Code As Long
    Dim Digit As Long
    Dim Index As Long
    Padded = String$(16 - Len(Text), "0") & Text
    For Index = First To First + 3
        Pieces(Index) = 0
    Next
    For Position = 1 To 16
        Code = AscW(Mid$(Padded, Position, 1))
        If Code <= 57 Then
            Digit = Code - 48
        ElseIf Code <= 70 Then
            Digit = Code - 55
        Else
            Digit = Code - 87
        End If
        Index = First + (16 - Position) \ 4
        Pieces(Index) = Pieces(Index) * 16 + Digit
    Next
End Sub

' Unpacks the 64 bits of a Double held as four 16-bit pieces.
Private Sub UnpackDoublePieces(Pieces() As Long, Result As FloatParts)
    Dim Biased As Long
    Dim FractionHigh As Long
    Dim FractionLow As Long
    Result.Negative = (Pieces(3) >= 32768)
    Biased = (Pieces(3) And 32767) \ 16
    ' Fraction bits 51 to 30, then 29 to 0.
    FractionHigh = (Pieces(3) And 15) * 262144 + Pieces(2) * 4 + Pieces(1) \ 16384
    FractionLow = (Pieces(1) And 16383) * 65536 + Pieces(0)
    Result.High = FractionHigh
    Result.Low = FractionLow
    Result.Exponent = 0
    If Biased = 2047 Then
        If FractionHigh = 0 And FractionLow = 0 Then
            Result.Kind = PartsInfinity
        Else
            Result.Kind = PartsNaN
        End If
    ElseIf Biased = 0 Then
        If FractionHigh = 0 And FractionLow = 0 Then
            Result.Kind = PartsZero
        Else
            Result.Kind = PartsFinite
            Result.Exponent = -1074
            NormalizeParts Result
        End If
    Else
        Result.Kind = PartsFinite
        Result.High = FractionHigh + Two22
        Result.Exponent = Biased - 1075
    End If
End Sub

' Unpacks the 32 bits of a Single, Pieces(1) and Pieces(0), into the 53-bit form.
Private Sub UnpackSinglePieces(Pieces() As Long, Result As FloatParts)
    Dim Biased As Long
    Dim Fraction As Long
    Result.Negative = (Pieces(1) >= 32768)
    Biased = (Pieces(1) And 32767) \ 128
    Fraction = (Pieces(1) And 127) * 65536 + Pieces(0)
    ' The 23 fraction bits become the top of the 52-bit fraction, as cvtss2sd moves a NaN's.
    Result.High = Fraction \ 2
    Result.Low = (Fraction And 1) * Two29
    Result.Exponent = 0
    If Biased = 255 Then
        If Fraction = 0 Then
            Result.Kind = PartsInfinity
        Else
            Result.Kind = PartsNaN
        End If
    ElseIf Biased = 0 Then
        If Fraction = 0 Then
            Result.Kind = PartsZero
        Else
            Result.Kind = PartsFinite
            Result.Exponent = -149 - 29
            NormalizeParts Result
        End If
    Else
        Result.Kind = PartsFinite
        Result.High = Result.High + Two22
        Result.Exponent = Biased - 150 - 29
    End If
End Sub

' Unpacks a Double held in a Whole.
Private Sub UnpackDouble(Bits As Whole, Result As FloatParts)
    Dim Pieces(0 To 3) As Long
    HexToPieces WholeToHex(Bits), Pieces, 0
    UnpackDoublePieces Pieces, Result
End Sub

' Unpacks a Single held in the low 32 bits of a Whole.
Private Sub UnpackSingle(Bits As Whole, Result As FloatParts)
    Dim Pieces(0 To 3) As Long
    HexToPieces WholeToHex(Bits), Pieces, 0
    UnpackSinglePieces Pieces, Result
End Sub

' A Double constant given as 16 hex digits.
Private Sub PartsFromHex(Text As String, Result As FloatParts)
    Dim Pieces(0 To 3) As Long
    HexToPieces Text, Pieces, 0
    UnpackDoublePieces Pieces, Result
End Sub

' Moves a non-zero significand up until it has 53 bits (a subnormal's), lowering Exponent.
Private Sub NormalizeParts(Value As FloatParts)
    If Value.High = 0 And Value.Low = 0 Then Exit Sub
    If Value.High = 0 Then
        Value.High = Value.Low \ 256
        Value.Low = (Value.Low And 255) * Two22
        Value.Exponent = Value.Exponent - 22
    End If
    Do While Value.High < Two22
        Value.High = Value.High * 2 + Value.Low \ Two29
        Value.Low = (Value.Low And (Two29 - 1)) * 2
        Value.Exponent = Value.Exponent - 1
    Loop
End Sub

' Moves the pair High * 2^30 + Low down by Count bits (0 to 53); the bits moved out are 0.
Private Sub ShiftPairRight(High As Long, Low As Long, ByVal Count As Long)
    If Count >= 30 Then
        Low = High \ PowerOfTwo(Count - 30)
        High = 0
    ElseIf Count > 0 Then
        Low = Low \ PowerOfTwo(Count) + (High And (PowerOfTwo(Count) - 1)) * PowerOfTwo(30 - Count)
        High = High \ PowerOfTwo(Count)
    End If
End Sub

' Packs a value of the Double format into the 64 bits of a Whole.
Private Function PackDouble(Value As FloatParts) As Whole
    Dim Biased As Long
    Dim FractionHigh As Long
    Dim FractionLow As Long
    Dim Top As Long
    Dim Upper As Long
    Dim Lower As Long
    Dim Result As Whole
    Dim Piece As Whole
    Select Case Value.Kind
    Case PartsInfinity
        Biased = 2047
    Case PartsNaN
        Biased = 2047
        FractionHigh = Value.High
        FractionLow = Value.Low
    Case PartsFinite
        Top = Value.Exponent + 52
        FractionHigh = Value.High
        FractionLow = Value.Low
        If Top >= -1022 Then
            Biased = Top + 1023
            FractionHigh = FractionHigh - Two22
        Else
            ShiftPairRight FractionHigh, FractionLow, -1022 - Top
        End If
    End Select
    ' Bits 63 to 32: sign, exponent, fraction bits 51 to 32.
    Upper = Biased * 1048576 + FractionHigh \ 4
    If Value.Negative Then Upper = Upper Or &H80000000
    Result = WholeShiftLeft(WholeFromLong(Upper), 32)
    ' Bits 31 to 0: fraction bits 31 to 0; bit 31 is added as two halves of 2^31.
    Lower = (FractionHigh And 1) * Two30 + FractionLow
    If Lower <> 0 Then
        Piece = WholeFromLong(Lower)
        Call WholeAdd(Result, Piece, Result)
    End If
    If (FractionHigh And 2) <> 0 Then
        Piece = WholeFromLong(Two30)
        Call WholeAdd(Result, Piece, Result)
        Call WholeAdd(Result, Piece, Result)
    End If
    PackDouble = Result
End Function

' Packs a value of the Single format into a Whole from 0 to 2^32 - 1.
Private Function PackSingle(Value As FloatParts) As Whole
    Dim Biased As Long
    Dim Fraction As Long
    Dim Significand As Long
    Dim Top As Long
    Dim Result As Whole
    Dim Piece As Whole
    Select Case Value.Kind
    Case PartsInfinity
        Biased = 255
    Case PartsNaN
        Biased = 255
        Fraction = Value.High * 2 + Value.Low \ Two29
    Case PartsFinite
        Significand = Value.High * 2 + Value.Low \ Two29
        Top = Value.Exponent + 52
        If Top >= -126 Then
            Biased = Top + 127
            Fraction = Significand - Two23
        Else
            Fraction = Significand \ PowerOfTwo(-126 - Top)
        End If
    End Select
    Result = WholeFromLong(Biased * Two23 + Fraction)
    If Value.Negative Then
        Piece = WholeFromLong(Two30)
        Call WholeAdd(Result, Piece, Result)
        Call WholeAdd(Result, Piece, Result)
    End If
    PackSingle = Result
End Function

' The 64 bits of a Whole as four 16-bit pieces at Pieces(First).
Private Sub WholePieces(Value As Whole, Pieces() As Long, ByVal First As Long)
    HexToPieces WholeToHex(Value), Pieces, First
End Sub

' Negates a two's complement number held in 16-bit pieces.
Private Sub NegatePieces(Pieces() As Long, ByVal Count As Long)
    Dim Index As Long
    Dim Carry As Long
    Carry = 1
    For Index = 0 To Count - 1
        Pieces(Index) = 65535 - Pieces(Index) + Carry
        If Pieces(Index) = 65536 Then
            Pieces(Index) = 0
            Carry = 1
        Else
            Carry = 0
        End If
    Next
End Sub

' Turns 16-bit pieces into 15-bit limbs; returns the count of limbs.
Private Function PiecesToLimbs(Pieces() As Long, ByVal Count As Long, Limbs() As Long) As Long
    Dim Index As Long
    Dim Buffer As Long
    Dim Held As Long
    Dim Used As Long
    For Index = 0 To Count - 1
        Buffer = Buffer + Pieces(Index) * PowerOfTwo(Held)
        Held = Held + 16
        Do While Held >= LimbBits
            Limbs(Used) = Buffer And LimbMask
            Buffer = Buffer \ LimbBase
            Held = Held - LimbBits
            Used = Used + 1
        Loop
    Next
    If Held > 0 Then
        Limbs(Used) = Buffer
        Used = Used + 1
    End If
    PiecesToLimbs = LimbsTrim(Limbs, Used)
End Function

' A signed 64-bit Whole rounded to the format.
Private Sub WholeToParts(Value As Whole, ByVal Target As Long, Result As FloatParts)
    Dim Pieces(0 To 3) As Long
    Dim Limbs(0 To 5) As Long
    Dim Count As Long
    Dim Negative As Boolean
    WholePieces Value, Pieces, 0
    Negative = (Pieces(3) >= 32768)
    If Negative Then NegatePieces Pieces, 4
    Count = PiecesToLimbs(Pieces, 4, Limbs)
    Call RoundExact(Limbs, Count, 0, Negative, False, Target, Result)
End Sub

' A signed 128-bit whole number (two Wholes) rounded to the format.
Private Sub PairToParts(High As Whole, Low As Whole, ByVal Target As Long, Result As FloatParts)
    Dim Pieces(0 To 7) As Long
    Dim Limbs(0 To 9) As Long
    Dim Count As Long
    Dim Negative As Boolean
    WholePieces Low, Pieces, 0
    WholePieces High, Pieces, 4
    Negative = (Pieces(7) >= 32768)
    If Negative Then NegatePieces Pieces, 8
    Count = PiecesToLimbs(Pieces, 8, Limbs)
    Call RoundExact(Limbs, Count, 0, Negative, False, Target, Result)
End Sub

' ---------------------------------------------------------------------------------------
' Whole numbers in 15-bit limbs (Limbs(0) the lowest); Count limbs are in use
' ---------------------------------------------------------------------------------------

' 2 to the power Count, for Count from 0 to 30.
Private Function PowerOfTwo(ByVal Count As Long) As Long
    Select Case Count
    Case 0: PowerOfTwo = 1
    Case 1: PowerOfTwo = 2
    Case 2: PowerOfTwo = 4
    Case 3: PowerOfTwo = 8
    Case 4: PowerOfTwo = 16
    Case 5: PowerOfTwo = 32
    Case 6: PowerOfTwo = 64
    Case 7: PowerOfTwo = 128
    Case 8: PowerOfTwo = 256
    Case 9: PowerOfTwo = 512
    Case 10: PowerOfTwo = 1024
    Case 11: PowerOfTwo = 2048
    Case 12: PowerOfTwo = 4096
    Case 13: PowerOfTwo = 8192
    Case 14: PowerOfTwo = 16384
    Case 15: PowerOfTwo = 32768
    Case 16: PowerOfTwo = 65536
    Case 17: PowerOfTwo = 131072
    Case 18: PowerOfTwo = 262144
    Case 19: PowerOfTwo = 524288
    Case 20: PowerOfTwo = 1048576
    Case 21: PowerOfTwo = 2097152
    Case 22: PowerOfTwo = 4194304
    Case 23: PowerOfTwo = 8388608
    Case 24: PowerOfTwo = 16777216
    Case 25: PowerOfTwo = 33554432
    Case 26: PowerOfTwo = 67108864
    Case 27: PowerOfTwo = 134217728
    Case 28: PowerOfTwo = 268435456
    Case 29: PowerOfTwo = 536870912
    Case 30: PowerOfTwo = 1073741824
    End Select
End Function

' The count of limbs without the zero limbs at the top.
Private Function LimbsTrim(Limbs() As Long, ByVal Count As Long) As Long
    Do While Count > 0
        If Limbs(Count - 1) <> 0 Then Exit Do
        Count = Count - 1
    Loop
    LimbsTrim = Count
End Function

' The count of bits of the whole number, 0 for 0.
Private Function LimbsBitLength(Limbs() As Long, ByVal Count As Long) As Long
    Dim Index As Long
    Dim Top As Long
    Dim Length As Long
    For Index = Count - 1 To 0 Step -1
        If Limbs(Index) <> 0 Then
            Top = Limbs(Index)
            Do While Top > 0
                Top = Top \ 2
                Length = Length + 1
            Loop
            LimbsBitLength = Index * LimbBits + Length
            Exit Function
        End If
    Next
End Function

' Bits Position to Position + Width - 1 of the whole number (Width 1 to 30) as a Long.
' Bits below 0 and above the last limb are 0.
Private Function LimbsGetBits(Limbs() As Long, ByVal Count As Long, ByVal Position As Long, ByVal Width As Long) As Long
    Dim Index As Long
    Dim Offset As Long
    Dim Got As Long
    Dim Piece As Long
    Dim Value As Long
    If Position < 0 Then
        If Position + Width <= 0 Then Exit Function
        LimbsGetBits = LimbsGetBits(Limbs, Count, 0, Width + Position) * PowerOfTwo(-Position)
        Exit Function
    End If
    Index = Position \ LimbBits
    Offset = Position - Index * LimbBits
    If Index < Count Then Value = Limbs(Index) \ PowerOfTwo(Offset)
    Got = LimbBits - Offset
    Do While Got < Width
        Index = Index + 1
        If Index < Count Then
            Piece = Limbs(Index)
        Else
            Piece = 0
        End If
        If Width - Got < LimbBits Then Piece = Piece And (PowerOfTwo(Width - Got) - 1)
        Value = Value + Piece * PowerOfTwo(Got)
        Got = Got + LimbBits
    Loop
    LimbsGetBits = Value And (PowerOfTwo(Width) - 1)
End Function

' Tells whether any bit below Position is set.
Private Function LimbsAnyBelow(Limbs() As Long, ByVal Count As Long, ByVal Position As Long) As Boolean
    Dim Index As Long
    Dim Last As Long
    If Position <= 0 Then Exit Function
    Last = Position \ LimbBits
    For Index = 0 To Last - 1
        If Index >= Count Then Exit Function
        If Limbs(Index) <> 0 Then
            LimbsAnyBelow = True
            Exit Function
        End If
    Next
    If Last < Count Then
        If (Limbs(Last) And (PowerOfTwo(Position - Last * LimbBits) - 1)) <> 0 Then LimbsAnyBelow = True
    End If
End Function

' Target = Source moved Shift bits up; returns the count of limbs. Target must hold
' SourceCount + Shift \ 15 + 1 limbs.
Private Function LimbsShiftLeft(Source() As Long, ByVal SourceCount As Long, ByVal Shift As Long, Target() As Long) As Long
    Dim Skip As Long
    Dim Factor As Long
    Dim Index As Long
    Dim Value As Long
    Dim Carry As Long
    Skip = Shift \ LimbBits
    Factor = PowerOfTwo(Shift - Skip * LimbBits)
    For Index = 0 To Skip - 1
        Target(Index) = 0
    Next
    For Index = 0 To SourceCount - 1
        Value = Source(Index) * Factor + Carry
        Target(Skip + Index) = Value And LimbMask
        Carry = Value \ LimbBase
    Next
    Target(Skip + SourceCount) = Carry
    LimbsShiftLeft = LimbsTrim(Target, Skip + SourceCount + 1)
End Function

' Target = Source moved Shift bits down (bits moved out are lost); returns the count.
Private Function LimbsShiftRight(Source() As Long, ByVal SourceCount As Long, ByVal Shift As Long, Target() As Long) As Long
    Dim Index As Long
    Dim Count As Long
    Count = (LimbsBitLength(Source, SourceCount) - Shift + LimbBits - 1) \ LimbBits
    If Count < 0 Then Count = 0
    For Index = 0 To Count - 1
        Target(Index) = LimbsGetBits(Source, SourceCount, Shift + Index * LimbBits, LimbBits)
    Next
    LimbsShiftRight = LimbsTrim(Target, Count)
End Function

' -1, 0 or 1 as A is less than, equal to or greater than B.
Private Function LimbsCompare(A() As Long, ByVal ACount As Long, B() As Long, ByVal BCount As Long) As Long
    Dim Index As Long
    ACount = LimbsTrim(A, ACount)
    BCount = LimbsTrim(B, BCount)
    If ACount <> BCount Then
        If ACount > BCount Then LimbsCompare = 1 Else LimbsCompare = -1
        Exit Function
    End If
    For Index = ACount - 1 To 0 Step -1
        If A(Index) <> B(Index) Then
            If A(Index) > B(Index) Then LimbsCompare = 1 Else LimbsCompare = -1
            Exit Function
        End If
    Next
End Function

' Result = A + B; returns the count. Result must hold one limb more than the longer.
Private Function LimbsAdd(A() As Long, ByVal ACount As Long, B() As Long, ByVal BCount As Long, Result() As Long) As Long
    Dim Index As Long
    Dim Value As Long
    Dim Carry As Long
    Dim Count As Long
    Count = ACount
    If BCount > Count Then Count = BCount
    For Index = 0 To Count - 1
        Value = Carry
        If Index < ACount Then Value = Value + A(Index)
        If Index < BCount Then Value = Value + B(Index)
        Result(Index) = Value And LimbMask
        Carry = Value \ LimbBase
    Next
    Result(Count) = Carry
    LimbsAdd = LimbsTrim(Result, Count + 1)
End Function

' Result = A - B for A at least B; returns the count.
Private Function LimbsSubtract(A() As Long, ByVal ACount As Long, B() As Long, ByVal BCount As Long, Result() As Long) As Long
    Dim Index As Long
    Dim Value As Long
    Dim Borrow As Long
    For Index = 0 To ACount - 1
        Value = A(Index) - Borrow
        If Index < BCount Then Value = Value - B(Index)
        If Value < 0 Then
            Value = Value + LimbBase
            Borrow = 1
        Else
            Borrow = 0
        End If
        Result(Index) = Value
    Next
    LimbsSubtract = LimbsTrim(Result, ACount)
End Function

' Limbs = Limbs * Factor + Addend (Factor and Addend below 2^15), growing the array.
Private Sub BigMultiplyAdd(Limbs() As Long, Count As Long, ByVal Factor As Long, ByVal Addend As Long)
    Dim Index As Long
    Dim Value As Long
    Dim Carry As Long
    Carry = Addend
    For Index = 0 To Count - 1
        Value = Limbs(Index) * Factor + Carry
        Limbs(Index) = Value And LimbMask
        Carry = Value \ LimbBase
    Next
    Do While Carry > 0
        If Count > UBound(Limbs) Then ReDim Preserve Limbs(0 To Count * 2 + 8)
        Limbs(Count) = Carry And LimbMask
        Carry = Carry \ LimbBase
        Count = Count + 1
    Loop
End Sub

' Limbs = Limbs \ Divisor (Divisor below 2^15); returns the remainder.
Private Function BigDivideSmall(Limbs() As Long, Count As Long, ByVal Divisor As Long) As Long
    Dim Index As Long
    Dim Value As Long
    Dim Remainder As Long
    For Index = Count - 1 To 0 Step -1
        Value = Remainder * LimbBase + Limbs(Index)
        Limbs(Index) = Value \ Divisor
        Remainder = Value - Limbs(Index) * Divisor
    Next
    Count = LimbsTrim(Limbs, Count)
    BigDivideSmall = Remainder
End Function

' Moves the whole number one bit down, in place.
Private Sub BigShiftRightOne(Limbs() As Long, Count As Long)
    Dim Index As Long
    For Index = 0 To Count - 1
        Limbs(Index) = Limbs(Index) \ 2
        If Index + 1 < Count Then
            If (Limbs(Index + 1) And 1) <> 0 Then Limbs(Index) = Limbs(Index) + 16384
        End If
    Next
    Count = LimbsTrim(Limbs, Count)
End Sub

' A = A - B in place, for A at least B.
Private Sub BigSubtractInPlace(A() As Long, ACount As Long, B() As Long, ByVal BCount As Long)
    Dim Index As Long
    Dim Value As Long
    Dim Borrow As Long
    For Index = 0 To ACount - 1
        If Index >= BCount And Borrow = 0 Then Exit For
        Value = A(Index) - Borrow
        If Index < BCount Then Value = Value - B(Index)
        If Value < 0 Then
            Value = Value + LimbBase
            Borrow = 1
        Else
            Borrow = 0
        End If
        A(Index) = Value
    Next
    ACount = LimbsTrim(A, ACount)
End Sub

' Quotient = Numerator \ Denominator (Denominator not 0); Numerator becomes the
' remainder. A long division one bit at a time: the quotients needed here are short, or
' the work is a constant worked out once.
Private Sub BigDivide(Numerator() As Long, NumeratorCount As Long, Denominator() As Long, ByVal DenominatorCount As Long, Quotient() As Long, QuotientCount As Long)
    Dim Shifted() As Long
    Dim ShiftedCount As Long
    Dim Shift As Long
    Dim Bit As Long
    Shift = LimbsBitLength(Numerator, NumeratorCount) - LimbsBitLength(Denominator, DenominatorCount)
    If Shift < 0 Then
        ReDim Quotient(0 To 0)
        QuotientCount = 0
        Exit Sub
    End If
    ReDim Shifted(0 To DenominatorCount + Shift \ LimbBits + 2)
    ShiftedCount = LimbsShiftLeft(Denominator, DenominatorCount, Shift, Shifted)
    ReDim Quotient(0 To Shift \ LimbBits + 1)
    For Bit = Shift To 0 Step -1
        If LimbsCompare(Numerator, NumeratorCount, Shifted, ShiftedCount) >= 0 Then
            BigSubtractInPlace Numerator, NumeratorCount, Shifted, ShiftedCount
            Quotient(Bit \ LimbBits) = Quotient(Bit \ LimbBits) + PowerOfTwo(Bit Mod LimbBits)
        End If
        If Bit > 0 Then BigShiftRightOne Shifted, ShiftedCount
    Next
    QuotientCount = LimbsTrim(Quotient, Shift \ LimbBits + 2)
End Sub

' The significand of a finite value moved Shift bits up (Shift 0 or more), in Limbs;
' returns the count. Limbs must hold (53 + Shift) \ 15 + 2 limbs.
Private Function SignificandLimbs(Value As FloatParts, ByVal Shift As Long, Limbs() As Long) As Long
    Dim Pieces(0 To 3) As Long
    Pieces(0) = Value.Low And LimbMask
    Pieces(1) = Value.Low \ LimbBase
    Pieces(2) = Value.High And LimbMask
    Pieces(3) = Value.High \ LimbBase
    SignificandLimbs = LimbsShiftLeft(Pieces, 4, Shift, Limbs)
End Function

' Puts 64 bits of the whole number, from bit First up, into a Whole.
Private Function LimbsToWholeBits(Limbs() As Long, ByVal Count As Long, ByVal First As Long) As Whole
    Dim Result As Whole
    Dim Piece As Whole
    Result = WholeShiftLeft(WholeFromLong(LimbsGetBits(Limbs, Count, First + 60, 4)), 60)
    Piece = WholeShiftLeft(WholeFromLong(LimbsGetBits(Limbs, Count, First + 30, 30)), 30)
    Call WholeAdd(Result, Piece, Result)
    Piece = WholeFromLong(LimbsGetBits(Limbs, Count, First, 30))
    Call WholeAdd(Result, Piece, Result)
    LimbsToWholeBits = Result
End Function

' The two's complement over 128 bits of a whole number of at most 9 limbs, in Pattern.
Private Sub LimbsTwosComplement(Magnitude() As Long, ByVal Count As Long, ByVal Negative As Boolean, Pattern() As Long)
    Dim Index As Long
    Dim Carry As Long
    For Index = 0 To 8
        If Index < Count Then Pattern(Index) = Magnitude(Index) Else Pattern(Index) = 0
    Next
    If Not Negative Then Exit Sub
    Carry = 1
    For Index = 0 To 8
        Pattern(Index) = LimbMask - Pattern(Index) + Carry
        If Pattern(Index) = LimbBase Then
            Pattern(Index) = 0
            Carry = 1
        Else
            Carry = 0
        End If
    Next
End Sub

' Tells whether a whole number with this sign fits Bits bits as a signed number: below
' 2^(Bits - 1), or exactly 2^(Bits - 1) when negative.
Private Function LimbsFitSigned(Magnitude() As Long, ByVal Count As Long, ByVal Negative As Boolean, ByVal Bits As Long) As Boolean
    Dim Length As Long
    Length = LimbsBitLength(Magnitude, Count)
    If Length < Bits Then
        LimbsFitSigned = True
    ElseIf Length = Bits And Negative Then
        LimbsFitSigned = Not LimbsAnyBelow(Magnitude, Count, Bits - 1)
    End If
End Function

' A whole number with a sign as a 64-bit Whole; returns False when it does not fit.
Private Function LimbsToWhole(Magnitude() As Long, ByVal Count As Long, ByVal Negative As Boolean, Result As Whole) As Boolean
    Dim Pattern(0 To 8) As Long
    If Not LimbsFitSigned(Magnitude, Count, Negative, 64) Then Exit Function
    LimbsTwosComplement Magnitude, Count, Negative, Pattern
    Result = LimbsToWholeBits(Pattern, 9, 0)
    LimbsToWhole = True
End Function

' A whole number with a sign as 128 bits in two Wholes; returns False when it does not fit.
Private Function LimbsToPair(Magnitude() As Long, ByVal Count As Long, ByVal Negative As Boolean, High As Whole, Low As Whole) As Boolean
    Dim Pattern(0 To 8) As Long
    If Not LimbsFitSigned(Magnitude, Count, Negative, 128) Then Exit Function
    LimbsTwosComplement Magnitude, Count, Negative, Pattern
    Low = LimbsToWholeBits(Pattern, 9, 0)
    High = LimbsToWholeBits(Pattern, 9, 64)
    LimbsToPair = True
End Function

' ---------------------------------------------------------------------------------------
' Rounding
' ---------------------------------------------------------------------------------------

' Rounds the exact value (-1)^Negative * Limbs * 2^Exponent, plus a positive amount below
' its last bit when Sticky, to the nearest value of the format, ties to even. A result
' below the smallest normal keeps the bits a subnormal holds; one beyond the largest
' finite value is infinity. Returns True when the result differs from the exact value.
Private Function RoundExact(Limbs() As Long, ByVal Count As Long, ByVal Exponent As Long, ByVal Negative As Boolean, ByVal Sticky As Boolean, ByVal Target As Long, Result As FloatParts) As Boolean
    Dim Precision As Long
    Dim Length As Long
    Dim Lowest As Long
    Dim Drop As Long
    Dim High As Long
    Dim Low As Long
    Dim Rest As Boolean
    Dim Inexact As Boolean
    If Target = FormatSingle Then Precision = 24 Else Precision = 53
    Result.Negative = Negative
    Result.Exponent = 0
    Result.High = 0
    Result.Low = 0
    Length = LimbsBitLength(Limbs, Count)
    If Length = 0 Then
        Result.Kind = PartsZero
        RoundExact = Sticky
        Exit Function
    End If
    ' The power of two of the result's lowest bit.
    Lowest = Exponent + Length - Precision
    If Target = FormatSingle Then
        If Lowest < -149 Then Lowest = -149
    ElseIf Lowest < -1074 Then
        Lowest = -1074
    End If
    Drop = Lowest - Exponent
    Low = LimbsGetBits(Limbs, Count, Drop, 30)
    High = LimbsGetBits(Limbs, Count, Drop + 30, 24)
    Inexact = Sticky
    If Drop > 0 Then
        Rest = Sticky Or LimbsAnyBelow(Limbs, Count, Drop - 1)
        If LimbsGetBits(Limbs, Count, Drop - 1, 1) <> 0 Then
            Inexact = True
            If Rest Or (Low And 1) <> 0 Then
                Low = Low + 1
                If Low = Two30 Then
                    Low = 0
                    High = High + 1
                End If
            End If
        ElseIf Rest Then
            Inexact = True
        End If
    End If
    ' A carry out of the top leaves a power of two one bit longer; then into the 53-bit form.
    If Target = FormatSingle Then
        If Low = 16777216 Then
            Low = Two23
            Lowest = Lowest + 1
        End If
        High = Low \ 2
        Low = (Low And 1) * Two29
        Lowest = Lowest - 29
    ElseIf High = Two23 Then
        High = Two22
        Lowest = Lowest + 1
    End If
    If High = 0 And Low = 0 Then
        Result.Kind = PartsZero
        RoundExact = Inexact
        Exit Function
    End If
    Result.Kind = PartsFinite
    Result.High = High
    Result.Low = Low
    Result.Exponent = Lowest
    NormalizeParts Result
    If Target = FormatSingle Then
        If Result.Exponent + 52 > 127 Then Result.Kind = PartsInfinity
    ElseIf Result.Exponent + 52 > 1023 Then
        Result.Kind = PartsInfinity
    End If
    If Result.Kind = PartsInfinity Then Inexact = True
    RoundExact = Inexact
End Function

' A finite value rounded to the format.
Private Sub RoundParts(Value As FloatParts, ByVal Target As Long, Result As FloatParts)
    Dim Limbs(0 To 4) As Long
    Dim Count As Long
    Dim Negative As Boolean
    Dim Exponent As Long
    Negative = Value.Negative
    Exponent = Value.Exponent
    Count = SignificandLimbs(Value, 0, Limbs)
    Call RoundExact(Limbs, Count, Exponent, Negative, False, Target, Result)
End Sub

' The whole number nearest to Limbs * 2^Exponent (ties to even), in Result.
Private Sub RoundLimbsToInteger(Limbs() As Long, ByVal Count As Long, ByVal Exponent As Long, Result() As Long, ResultCount As Long)
    Dim Drop As Long
    Dim Rest As Boolean
    If Exponent >= 0 Then
        ReDim Result(0 To Count + Exponent \ LimbBits + 2)
        ResultCount = LimbsShiftLeft(Limbs, Count, Exponent, Result)
        Exit Sub
    End If
    Drop = -Exponent
    ReDim Result(0 To Count + 1)
    ResultCount = LimbsShiftRight(Limbs, Count, Drop, Result)
    If LimbsGetBits(Limbs, Count, Drop - 1, 1) <> 0 Then
        Rest = LimbsAnyBelow(Limbs, Count, Drop - 1)
        If Rest Or (LimbsGetBits(Result, ResultCount, 0, 1) <> 0) Then BigMultiplyAdd Result, ResultCount, 1, 1
    End If
End Sub

' A finite or zero value rounded to a whole number, ties to even: its magnitude in
' Result. Returns False for a NaN or an infinity.
Private Function PartsToInteger(Value As FloatParts, Result() As Long, ResultCount As Long) As Boolean
    Dim Limbs(0 To 4) As Long
    Dim Count As Long
    If Value.Kind = PartsNaN Or Value.Kind = PartsInfinity Then Exit Function
    If Value.Kind = PartsZero Then
        ReDim Result(0 To 0)
        ResultCount = 0
    Else
        Count = SignificandLimbs(Value, 0, Limbs)
        RoundLimbsToInteger Limbs, Count, Value.Exponent, Result, ResultCount
    End If
    PartsToInteger = True
End Function

' A value rounded to a whole number, as a 64-bit Whole, with its status.
Private Function PartsToWhole(Value As FloatParts, Result As Whole) As FloatStatus
    Dim Magnitude() As Long
    Dim Count As Long
    If Not PartsToInteger(Value, Magnitude, Count) Then
        PartsToWhole = FloatOverflow
    ElseIf Not LimbsToWhole(Magnitude, Count, Value.Negative, Result) Then
        PartsToWhole = FloatOverflow
    End If
End Function

' A value rounded to a whole number, as 128 bits in two Wholes, with its status.
Private Function PartsToPair(Value As FloatParts, High As Whole, Low As Whole) As FloatStatus
    Dim Magnitude() As Long
    Dim Count As Long
    If Not PartsToInteger(Value, Magnitude, Count) Then
        PartsToPair = FloatOverflow
    ElseIf Not LimbsToPair(Magnitude, Count, Value.Negative, High, Low) Then
        PartsToPair = FloatOverflow
    End If
End Function

' \ (Remainder False) or Mod (Remainder True) of two Doubles of any size, as VB6 rounds
' them to whole numbers first (DoubleWholeDivide, DoubleWholeModulo).
Private Function WholeDivision(A As Whole, B As Whole, ByVal Remainder As Boolean, Result As Whole) As FloatStatus
    Dim X As FloatParts
    Dim Y As FloatParts
    Dim R As FloatParts
    Dim Dividend() As Long
    Dim DividendCount As Long
    Dim Divisor() As Long
    Dim DivisorCount As Long
    Dim Quotient() As Long
    Dim QuotientCount As Long
    UnpackDouble A, X
    UnpackDouble B, Y
    If Not PartsToInteger(X, Dividend, DividendCount) Or Not PartsToInteger(Y, Divisor, DivisorCount) Then
        DefaultNaN R
        Result = PackDouble(R)
        WholeDivision = FloatOverflow
        Exit Function
    End If
    If DivisorCount = 0 Then
        DefaultNaN R
        Result = PackDouble(R)
        WholeDivision = FloatDivisionByZero
        Exit Function
    End If
    BigDivide Dividend, DividendCount, Divisor, DivisorCount, Quotient, QuotientCount
    If Remainder Then
        Call RoundExact(Dividend, DividendCount, 0, X.Negative, False, FormatDouble, R)
    Else
        Call RoundExact(Quotient, QuotientCount, 0, X.Negative Xor Y.Negative, False, FormatDouble, R)
    End If
    ' A whole-number result of 0 has no sign.
    If R.Kind = PartsZero Then R.Negative = False
    Result = PackDouble(R)
End Function

' ---------------------------------------------------------------------------------------
' The basic operations on unpacked values
' ---------------------------------------------------------------------------------------

' Sets the default NaN: negative, quiet, no payload (SSE2's "real indefinite").
Private Sub DefaultNaN(Result As FloatParts)
    Result.Kind = PartsNaN
    Result.Negative = True
    Result.High = QuietBit
    Result.Low = 0
    Result.Exponent = 0
End Sub

' The NaN of a binary operation with a NaN operand: the first operand's if it is one,
' else the second's, made quiet.
Private Sub PropagateNaN(A As FloatParts, B As FloatParts, Result As FloatParts)
    If A.Kind = PartsNaN Then
        Result = A
    Else
        Result = B
    End If
    Result.High = Result.High Or QuietBit
End Sub

' Works out A + B exactly for finite operands, B's sign flipped when Subtract, into Limbs
' (Count limbs, times 2^Exponent, sign Negative); a zero sum is +0. When the exponents lie
' more than 66 bits apart, the smaller operand is replaced by one unit 67 bits below the
' larger's lowest bit with the same sign: it lies on the same side of the larger operand
' and no nearer to it than any rounding boundary, so every rounding gives the same result.
' Far is set then. Limbs must hold 11 limbs.
Private Sub SumExact(A As FloatParts, B As FloatParts, ByVal Subtract As Boolean, Limbs() As Long, Count As Long, Exponent As Long, Negative As Boolean, Far As Boolean)
    Dim First(0 To 10) As Long
    Dim Other(0 To 10) As Long
    Dim FirstCount As Long
    Dim OtherCount As Long
    Dim OtherNegative As Boolean
    Dim Gap As Long
    OtherNegative = (B.Negative Xor Subtract)
    Gap = A.Exponent - B.Exponent
    Far = (Gap > 66 Or Gap < -66)
    If Gap > 66 Then
        FirstCount = SignificandLimbs(A, 67, First)
        Other(0) = 1
        OtherCount = 1
        Exponent = A.Exponent - 67
    ElseIf Gap < -66 Then
        FirstCount = 1
        First(0) = 1
        OtherCount = SignificandLimbs(B, 67, Other)
        Exponent = B.Exponent - 67
    ElseIf Gap >= 0 Then
        FirstCount = SignificandLimbs(A, Gap, First)
        OtherCount = SignificandLimbs(B, 0, Other)
        Exponent = B.Exponent
    Else
        FirstCount = SignificandLimbs(A, 0, First)
        OtherCount = SignificandLimbs(B, -Gap, Other)
        Exponent = A.Exponent
    End If
    If A.Negative = OtherNegative Then
        Count = LimbsAdd(First, FirstCount, Other, OtherCount, Limbs)
        Negative = A.Negative
        Exit Sub
    End If
    Select Case LimbsCompare(First, FirstCount, Other, OtherCount)
    Case 1
        Count = LimbsSubtract(First, FirstCount, Other, OtherCount, Limbs)
        Negative = A.Negative
    Case -1
        Count = LimbsSubtract(Other, OtherCount, First, FirstCount, Limbs)
        Negative = OtherNegative
    Case Else
        Count = 0
        Negative = False
    End Select
End Sub

' Rounds A + B (A - B when Subtract) to the format, as addsd and subsd (addss, subss) do.
' The operands are values of the format.
Private Sub PartsAdd(A As FloatParts, B As FloatParts, ByVal Subtract As Boolean, ByVal Target As Long, Result As FloatParts)
    Dim X As FloatParts
    Dim Y As FloatParts
    Dim Limbs(0 To 10) As Long
    Dim Count As Long
    Dim Exponent As Long
    Dim Negative As Boolean
    Dim Far As Boolean
    X = A
    Y = B
    If Subtract Then Y.Negative = Not Y.Negative
    If X.Kind = PartsNaN Or Y.Kind = PartsNaN Then
        PropagateNaN A, B, Result
    ElseIf X.Kind = PartsInfinity Then
        If Y.Kind = PartsInfinity And Y.Negative <> X.Negative Then
            DefaultNaN Result
        Else
            Result = X
        End If
    ElseIf Y.Kind = PartsInfinity Then
        Result = Y
    ElseIf X.Kind = PartsZero Then
        If Y.Kind = PartsZero Then
            Result = X
            Result.Negative = (X.Negative And Y.Negative)
        Else
            Result = Y
        End If
    ElseIf Y.Kind = PartsZero Then
        Result = X
    Else
        SumExact X, Y, False, Limbs, Count, Exponent, Negative, Far
        Call RoundExact(Limbs, Count, Exponent, Negative, False, Target, Result)
    End If
End Sub

' The exact product of two finite values in Limbs (8 limbs); returns the count.
Private Function ProductExact(A As FloatParts, B As FloatParts, Limbs() As Long, Exponent As Long) As Long
    Dim X(0 To 3) As Long
    Dim Y(0 To 3) As Long
    Dim I As Long
    Dim J As Long
    Dim Value As Long
    Dim Carry As Long
    X(0) = A.Low And LimbMask
    X(1) = A.Low \ LimbBase
    X(2) = A.High And LimbMask
    X(3) = A.High \ LimbBase
    Y(0) = B.Low And LimbMask
    Y(1) = B.Low \ LimbBase
    Y(2) = B.High And LimbMask
    Y(3) = B.High \ LimbBase
    For I = 0 To 7
        Limbs(I) = 0
    Next
    For I = 0 To 3
        Carry = 0
        For J = 0 To 3
            Value = Limbs(I + J) + X(I) * Y(J) + Carry
            Limbs(I + J) = Value And LimbMask
            Carry = Value \ LimbBase
        Next
        Limbs(I + 4) = Carry
    Next
    Exponent = A.Exponent + B.Exponent
    ProductExact = LimbsTrim(Limbs, 8)
End Function

' Rounds A * B to the format, as mulsd (mulss) does.
Private Sub PartsMultiply(A As FloatParts, B As FloatParts, ByVal Target As Long, Result As FloatParts)
    Dim X As FloatParts
    Dim Y As FloatParts
    Dim Limbs(0 To 8) As Long
    Dim Count As Long
    Dim Exponent As Long
    X = A
    Y = B
    If X.Kind = PartsNaN Or Y.Kind = PartsNaN Then
        PropagateNaN X, Y, Result
    ElseIf X.Kind = PartsInfinity Or Y.Kind = PartsInfinity Then
        If X.Kind = PartsZero Or Y.Kind = PartsZero Then
            DefaultNaN Result
        Else
            Result.Kind = PartsInfinity
            Result.Negative = (X.Negative Xor Y.Negative)
        End If
    ElseIf X.Kind = PartsZero Or Y.Kind = PartsZero Then
        Result.Kind = PartsZero
        Result.Negative = (X.Negative Xor Y.Negative)
    Else
        Count = ProductExact(X, Y, Limbs, Exponent)
        Call RoundExact(Limbs, Count, Exponent, X.Negative Xor Y.Negative, False, Target, Result)
    End If
End Sub

' The quotient of two finite values' significands to 56 bits, floor(A * 2^55 / B), in
' Limbs (4 limbs), with Sticky set when a remainder is left; a restoring division one bit
' at a time on 54-bit numbers held as a pair of Longs (30 bits low).
Private Function QuotientExact(A As FloatParts, B As FloatParts, Limbs() As Long, Exponent As Long, Sticky As Boolean) As Long
    Dim RemainderHigh As Long
    Dim RemainderLow As Long
    Dim QuotientHigh As Long
    Dim QuotientLow As Long
    Dim Bit As Long
    Dim Index As Long
    RemainderHigh = A.High
    RemainderLow = A.Low
    For Index = 0 To 55
        If RemainderHigh > B.High Or (RemainderHigh = B.High And RemainderLow >= B.Low) Then
            RemainderLow = RemainderLow - B.Low
            RemainderHigh = RemainderHigh - B.High
            If RemainderLow < 0 Then
                RemainderLow = RemainderLow + Two30
                RemainderHigh = RemainderHigh - 1
            End If
            Bit = 1
        Else
            Bit = 0
        End If
        QuotientHigh = QuotientHigh * 2 + QuotientLow \ Two29
        QuotientLow = (QuotientLow And (Two29 - 1)) * 2 + Bit
        RemainderHigh = RemainderHigh * 2 + RemainderLow \ Two29
        RemainderLow = (RemainderLow And (Two29 - 1)) * 2
    Next
    Sticky = (RemainderHigh <> 0 Or RemainderLow <> 0)
    Limbs(0) = QuotientLow And LimbMask
    Limbs(1) = QuotientLow \ LimbBase
    Limbs(2) = QuotientHigh And LimbMask
    Limbs(3) = QuotientHigh \ LimbBase
    Exponent = A.Exponent - B.Exponent - 55
    QuotientExact = LimbsTrim(Limbs, 4)
End Function

' Rounds A / B to the format, as divsd (divss) does.
Private Sub PartsDivide(A As FloatParts, B As FloatParts, ByVal Target As Long, Result As FloatParts)
    Dim X As FloatParts
    Dim Y As FloatParts
    Dim Limbs(0 To 4) As Long
    Dim Count As Long
    Dim Exponent As Long
    Dim Sticky As Boolean
    X = A
    Y = B
    If X.Kind = PartsNaN Or Y.Kind = PartsNaN Then
        PropagateNaN X, Y, Result
    ElseIf X.Kind = PartsInfinity Then
        If Y.Kind = PartsInfinity Then
            DefaultNaN Result
        Else
            Result.Kind = PartsInfinity
            Result.Negative = (X.Negative Xor Y.Negative)
        End If
    ElseIf Y.Kind = PartsInfinity Then
        Result.Kind = PartsZero
        Result.Negative = (X.Negative Xor Y.Negative)
    ElseIf Y.Kind = PartsZero Then
        If X.Kind = PartsZero Then
            DefaultNaN Result
        Else
            Result.Kind = PartsInfinity
            Result.Negative = (X.Negative Xor Y.Negative)
        End If
    ElseIf X.Kind = PartsZero Then
        Result.Kind = PartsZero
        Result.Negative = (X.Negative Xor Y.Negative)
    Else
        Count = QuotientExact(X, Y, Limbs, Exponent, Sticky)
        Call RoundExact(Limbs, Count, Exponent, X.Negative Xor Y.Negative, Sticky, Target, Result)
    End If
End Sub

' The order of two values: FloatUnordered when either is a NaN; -0 equals +0.
Private Function PartsCompare(A As FloatParts, B As FloatParts) As FloatOrder
    Dim SignA As Long
    Dim SignB As Long
    Dim Order As Long
    If A.Kind = PartsNaN Or B.Kind = PartsNaN Then
        PartsCompare = FloatUnordered
        Exit Function
    End If
    If A.Kind <> PartsZero Then
        If A.Negative Then SignA = -1 Else SignA = 1
    End If
    If B.Kind <> PartsZero Then
        If B.Negative Then SignB = -1 Else SignB = 1
    End If
    If SignA <> SignB Then
        If SignA > SignB Then PartsCompare = FloatGreater Else PartsCompare = FloatLess
        Exit Function
    End If
    If SignA = 0 Then Exit Function
    ' The same sign, neither zero: compare the magnitudes.
    If A.Kind <> B.Kind Then
        If A.Kind = PartsInfinity Then Order = 1 Else Order = -1
    ElseIf A.Kind = PartsFinite Then
        If A.Exponent <> B.Exponent Then
            If A.Exponent > B.Exponent Then Order = 1 Else Order = -1
        ElseIf A.High <> B.High Then
            If A.High > B.High Then Order = 1 Else Order = -1
        ElseIf A.Low <> B.Low Then
            If A.Low > B.Low Then Order = 1 Else Order = -1
        End If
    End If
    PartsCompare = Order * SignA
End Function

' ---------------------------------------------------------------------------------------
' Error-free transformations and double-double arithmetic for ^ (Target-Design 6.9)
' ---------------------------------------------------------------------------------------

' Sets +0.
Private Sub ZeroParts(Result As FloatParts)
    Result.Kind = PartsZero
    Result.Negative = False
    Result.Exponent = 0
    Result.High = 0
    Result.Low = 0
End Sub

' The exact value in Limbs (frame Exponent, sign Negative) minus Rounded, its rounding to a
' Double, as a Double; exact, because the difference has at most 53 bits wherever TwoSum
' and TwoProduct use it. A zero remainder when Rounded is not finite or does not lie in the
' frame (a subnormal or infinite rounding; no path to it is known, but Held could not hold
' it).
Private Sub RoundingRemainder(Limbs() As Long, ByVal Count As Long, ByVal Exponent As Long, ByVal Negative As Boolean, Rounded As FloatParts, Remainder As FloatParts)
    Dim Held(0 To 12) As Long
    Dim HeldCount As Long
    Dim Difference(0 To 12) As Long
    Dim DifferenceCount As Long
    Dim Shift As Long
    Shift = Rounded.Exponent - Exponent
    ' Held takes (53 + Shift) \ 15 + 2 limbs (SignificandLimbs): at most 13 for a Shift of 112.
    If Rounded.Kind <> PartsFinite Or Shift < 0 Or Shift > 112 Then
        ZeroParts Remainder
        Exit Sub
    End If
    HeldCount = SignificandLimbs(Rounded, Shift, Held)
    Select Case LimbsCompare(Limbs, Count, Held, HeldCount)
    Case 1
        DifferenceCount = LimbsSubtract(Limbs, Count, Held, HeldCount, Difference)
        Call RoundExact(Difference, DifferenceCount, Exponent, Negative, False, FormatDouble, Remainder)
    Case -1
        DifferenceCount = LimbsSubtract(Held, HeldCount, Limbs, Count, Difference)
        Call RoundExact(Difference, DifferenceCount, Exponent, Not Negative, False, FormatDouble, Remainder)
    Case Else
        ZeroParts Remainder
    End Select
End Sub

' Sum = A + B rounded and Remainder = (A + B) - Sum exactly, as Knuth's TwoSum gives them.
Private Sub TwoSum(A As FloatParts, B As FloatParts, Sum As FloatParts, Remainder As FloatParts)
    Dim X As FloatParts
    Dim Y As FloatParts
    Dim Limbs(0 To 10) As Long
    Dim Count As Long
    Dim Exponent As Long
    Dim Negative As Boolean
    Dim Far As Boolean
    X = A
    Y = B
    If X.Kind <> PartsFinite Or Y.Kind <> PartsFinite Then
        PartsAdd X, Y, False, FormatDouble, Sum
        ZeroParts Remainder
        Exit Sub
    End If
    SumExact X, Y, False, Limbs, Count, Exponent, Negative, Far
    If Far Then
        If X.Exponent > Y.Exponent Then
            Sum = X
            Remainder = Y
        Else
            Sum = Y
            Remainder = X
        End If
    ElseIf RoundExact(Limbs, Count, Exponent, Negative, False, FormatDouble, Sum) Then
        RoundingRemainder Limbs, Count, Exponent, Negative, Sum, Remainder
    Else
        ZeroParts Remainder
    End If
End Sub

' Product = A * B rounded and Remainder = A * B - Product exactly, as Dekker's TwoProduct
' gives them for operands far from overflow and underflow.
Private Sub TwoProduct(A As FloatParts, B As FloatParts, Product As FloatParts, Remainder As FloatParts)
    Dim X As FloatParts
    Dim Y As FloatParts
    Dim Limbs(0 To 8) As Long
    Dim Count As Long
    Dim Exponent As Long
    X = A
    Y = B
    If X.Kind <> PartsFinite Or Y.Kind <> PartsFinite Then
        PartsMultiply X, Y, FormatDouble, Product
        ZeroParts Remainder
        Exit Sub
    End If
    Count = ProductExact(X, Y, Limbs, Exponent)
    If RoundExact(Limbs, Count, Exponent, X.Negative Xor Y.Negative, False, FormatDouble, Product) Then
        RoundingRemainder Limbs, Count, Exponent, X.Negative Xor Y.Negative, Product, Remainder
    Else
        ZeroParts Remainder
    End If
End Sub

' X * Y in double-double: TwoProduct of the high parts, plus the two cross products.
Private Sub DDMultiply(X As DoubleDouble, Y As DoubleDouble, Result As DoubleDouble)
    Dim P As FloatParts
    Dim E As FloatParts
    Dim T1 As FloatParts
    Dim T2 As FloatParts
    Dim T As FloatParts
    Dim Z As DoubleDouble
    TwoProduct X.High, Y.High, P, E
    PartsMultiply X.High, Y.Low, FormatDouble, T1
    PartsMultiply X.Low, Y.High, FormatDouble, T2
    PartsAdd T1, T2, False, FormatDouble, T
    PartsAdd E, T, False, FormatDouble, E
    TwoSum P, E, Z.High, Z.Low
    Result = Z
End Sub

' X * D in double-double, D a Double.
Private Sub DDMultiplyDouble(X As DoubleDouble, D As FloatParts, Result As DoubleDouble)
    Dim P As FloatParts
    Dim E As FloatParts
    Dim T As FloatParts
    Dim Z As DoubleDouble
    TwoProduct X.High, D, P, E
    PartsMultiply X.Low, D, FormatDouble, T
    PartsAdd E, T, False, FormatDouble, E
    TwoSum P, E, Z.High, Z.Low
    Result = Z
End Sub

' X + Y in double-double, the accurate sum of both parts.
Private Sub DDAdd(X As DoubleDouble, Y As DoubleDouble, Result As DoubleDouble)
    Dim S As FloatParts
    Dim E As FloatParts
    Dim T As FloatParts
    Dim F As FloatParts
    Dim Z As DoubleDouble
    TwoSum X.High, Y.High, S, E
    TwoSum X.Low, Y.Low, T, F
    PartsAdd E, T, False, FormatDouble, E
    TwoSum S, E, S, E
    PartsAdd E, F, False, FormatDouble, E
    TwoSum S, E, Z.High, Z.Low
    Result = Z
End Sub

' X + D in double-double, D a Double.
Private Sub DDAddDouble(X As DoubleDouble, D As FloatParts, Result As DoubleDouble)
    Dim S As FloatParts
    Dim E As FloatParts
    Dim Z As DoubleDouble
    TwoSum X.High, D, S, E
    PartsAdd E, X.Low, False, FormatDouble, E
    TwoSum S, E, Z.High, Z.Low
    Result = Z
End Sub

' -X in double-double.
Private Sub DDNegate(X As DoubleDouble, Result As DoubleDouble)
    Result = X
    Result.High.Negative = Not Result.High.Negative
    Result.Low.Negative = Not Result.Low.Negative
End Sub

' X / Y in double-double: three quotient digits, each from the remainder so far.
Private Sub DDDivide(X As DoubleDouble, Y As DoubleDouble, Result As DoubleDouble)
    Dim Q1 As FloatParts
    Dim Q2 As FloatParts
    Dim Q3 As FloatParts
    Dim R As DoubleDouble
    Dim P As DoubleDouble
    Dim Z As DoubleDouble
    PartsDivide X.High, Y.High, FormatDouble, Q1
    DDMultiplyDouble Y, Q1, P
    DDNegate P, P
    DDAdd X, P, R
    PartsDivide R.High, Y.High, FormatDouble, Q2
    DDMultiplyDouble Y, Q2, P
    DDNegate P, P
    DDAdd R, P, R
    PartsDivide R.High, Y.High, FormatDouble, Q3
    TwoSum Q1, Q2, Z.High, Z.Low
    DDAddDouble Z, Q3, Result
End Sub

' X times 2^Count, exactly (the values stay far from overflow and underflow).
Private Sub DDScale(X As DoubleDouble, ByVal Count As Long)
    If X.High.Kind = PartsFinite Then X.High.Exponent = X.High.Exponent + Count
    If X.Low.Kind = PartsFinite Then X.Low.Exponent = X.Low.Exponent + Count
End Sub

' A double-double from one Double.
Private Sub DDFromParts(Value As FloatParts, Result As DoubleDouble)
    Result.High = Value
    ZeroParts Result.Low
End Sub

' A double-double constant given as 33 characters: the high and the low Double in hex.
Private Sub DDFromHex(Text As String, Result As DoubleDouble)
    PartsFromHex Left$(Text, 16), Result.High
    PartsFromHex Mid$(Text, 18, 16), Result.Low
End Sub

' A Long (not the smallest Long) as a Double.
Private Sub LongToParts(ByVal Value As Long, Result As FloatParts)
    Dim Limbs(0 To 2) As Long
    Dim Magnitude As Long
    Magnitude = Abs(Value)
    Limbs(0) = Magnitude And LimbMask
    Limbs(1) = (Magnitude \ LimbBase) And LimbMask
    Limbs(2) = Magnitude \ 1073741824
    Call RoundExact(Limbs, 3, 0, Value < 0, False, FormatDouble, Result)
End Sub

' A whole-numbered Double below 2^31 in size as a Long.
Private Function PartsToLong(Value As FloatParts) As Long
    Dim High As Long
    Dim Low As Long
    If Value.Kind <> PartsFinite Then Exit Function
    High = Value.High
    Low = Value.Low
    ShiftPairRight High, Low, -Value.Exponent
    ' Below 2^31: High is 0 or 1.
    Low = High * Two30 + Low
    If Value.Negative Then PartsToLong = -Low Else PartsToLong = Low
End Function

' 1 / (2k + 1), the terms of the series for the logarithm, as double-double constants.
Private Function OddInverseHex(ByVal Index As Long) As String
    Select Case Index
    Case 0: OddInverseHex = "3FF0000000000000 0000000000000000"
    Case 1: OddInverseHex = "3FD5555555555555 3C75555555555555"
    Case 2: OddInverseHex = "3FC999999999999A BC6999999999999A"
    Case 3: OddInverseHex = "3FC2492492492492 3C62492492492492"
    Case 4: OddInverseHex = "3FBC71C71C71C71C 3C5C71C71C71C71C"
    Case 5: OddInverseHex = "3FB745D1745D1746 BC4745D1745D1746"
    Case 6: OddInverseHex = "3FB3B13B13B13B14 BC53B13B13B13B14"
    Case 7: OddInverseHex = "3FB1111111111111 3C31111111111111"
    Case 8: OddInverseHex = "3FAE1E1E1E1E1E1E 3C2E1E1E1E1E1E1E"
    Case 9: OddInverseHex = "3FAAF286BCA1AF28 3C4AF286BCA1AF28"
    Case 10: OddInverseHex = "3FA8618618618618 3C48618618618618"
    Case 11: OddInverseHex = "3FA642C8590B2164 3C3642C8590B2164"
    Case 12: OddInverseHex = "3FA47AE147AE147B BC2EB851EB851EB8"
    Case 13: OddInverseHex = "3FA2F684BDA12F68 3C42F684BDA12F68"
    Case 14: OddInverseHex = "3FA1A7B9611A7B96 3C21A7B9611A7B96"
    Case 15: OddInverseHex = "3FA0842108421084 3C30842108421084"
    Case 16: OddInverseHex = "3F9F07C1F07C1F08 BC2F07C1F07C1F08"
    Case 17: OddInverseHex = "3F9D41D41D41D41D 3C30750750750750"
    Case 18: OddInverseHex = "3F9BACF914C1BAD0 BC3BACF914C1BAD0"
    Case 19: OddInverseHex = "3F9A41A41A41A41A 3C30690690690690"
    Case 20: OddInverseHex = "3F98F9C18F9C18FA BC2F3831F3831F38"
    Case 21: OddInverseHex = "3F97D05F417D05F4 3C17D05F417D05F4"
    Case Else: OddInverseHex = "3F96C16C16C16C17 BC2F49F49F49F49F"
    End Select
End Function

' 1 / k!, the terms of the series for the exponential, as double-double constants.
Private Function FactorialInverseHex(ByVal Index As Long) As String
    Select Case Index
    Case 0, 1: FactorialInverseHex = "3FF0000000000000 0000000000000000"
    Case 2: FactorialInverseHex = "3FE0000000000000 0000000000000000"
    Case 3: FactorialInverseHex = "3FC5555555555555 3C65555555555555"
    Case 4: FactorialInverseHex = "3FA5555555555555 3C45555555555555"
    Case 5: FactorialInverseHex = "3F81111111111111 3C01111111111111"
    Case 6: FactorialInverseHex = "3F56C16C16C16C17 BBEF49F49F49F49F"
    Case 7: FactorialInverseHex = "3F2A01A01A01A01A 3B6A01A01A01A01A"
    Case 8: FactorialInverseHex = "3EFA01A01A01A01A 3B3A01A01A01A01A"
    Case 9: FactorialInverseHex = "3EC71DE3A556C734 BB6C154F8DDC6C00"
    Case 10: FactorialInverseHex = "3E927E4FB7789F5C 3B3CBBC05B4FA99A"
    Case Else: FactorialInverseHex = "3E5AE64567F544E4 BAFC062E06D1F209"
    End Select
End Function

' The exact value (High + Low) * 2^BinaryExponent of a double-double rounded once to a Double,
' into the normal or the subnormal range or to infinity.
Private Sub DDRoundScaled(X As DoubleDouble, ByVal BinaryExponent As Long, Result As FloatParts)
    Dim Limbs(0 To 10) As Long
    Dim Count As Long
    Dim Exponent As Long
    Dim Negative As Boolean
    Dim Far As Boolean
    If X.Low.Kind <> PartsFinite Then
        Result = X.High
        If Result.Kind = PartsFinite Then
            Result.Exponent = Result.Exponent + BinaryExponent
            RoundParts Result, FormatDouble, Result
        End If
        Exit Sub
    End If
    SumExact X.High, X.Low, False, Limbs, Count, Exponent, Negative, Far
    Call RoundExact(Limbs, Count, Exponent + BinaryExponent, Negative, False, FormatDouble, Result)
End Sub

' ---------------------------------------------------------------------------------------
' ^ (Target-Design 6.9)
' ---------------------------------------------------------------------------------------

' Base ^ Exponent for Doubles, VB6's ^: one algorithm built from IEEE basic operations in
' double-double, accurate to within one unit in the last place. A whole exponent below
' 2^31 in size is worked out by repeated squaring, any other exponent as 2^(y log2 x). The
' base's binary exponent is kept apart and every intermediate mantissa stays in [1, 2);
' only the final scaling rounds into the normal or subnormal range. Error 5 for 0 to a
' negative power and for a negative base with a fractional exponent; error 6 when the
' result overflows, and for a NaN or an infinity (the default NaN then). x ^ 0 is 1.
Public Function DoublePower(BaseValue As Whole, Exponent As Whole, Result As Whole) As FloatStatus
    Dim X As FloatParts
    Dim Y As FloatParts
    Dim R As FloatParts
    Dim Mantissa As FloatParts
    Dim IsWhole As Boolean
    Dim Odd As Boolean
    Dim Negative As Boolean
    Dim Status As FloatStatus
    UnpackDouble BaseValue, X
    UnpackDouble Exponent, Y
    If X.Kind = PartsNaN Or X.Kind = PartsInfinity Or Y.Kind = PartsNaN Or Y.Kind = PartsInfinity Then
        DefaultNaN R
        Result = PackDouble(R)
        DoublePower = FloatOverflow
        Exit Function
    End If
    If Y.Kind = PartsZero Then
        PartsFromHex "3FF0000000000000", R
        Result = PackDouble(R)
        Exit Function
    End If
    WholeExponent Y, IsWhole, Odd
    If X.Kind = PartsZero Then
        If Y.Negative Then
            R.Kind = PartsInfinity
            R.Negative = False
            Result = PackDouble(R)
            DoublePower = FloatInvalidCall
            Exit Function
        End If
        R = X
        R.Negative = (X.Negative And Odd)
        Result = PackDouble(R)
        Exit Function
    End If
    If X.Negative Then
        If Not IsWhole Then
            DefaultNaN R
            Result = PackDouble(R)
            DoublePower = FloatInvalidCall
            Exit Function
        End If
        Negative = Odd
    End If
    ' An exponent below 2^-500 in size gives 1: |y ln x| < 2^-490 rounds to 1, and the
    ' double-double steps would meet subnormal values, where they are not exact.
    If Y.Exponent + 52 < -500 Then
        PartsFromHex "3FF0000000000000", R
        R.Negative = Negative
        Result = PackDouble(R)
        Exit Function
    End If
    ' The base as Mantissa in [1, 2) times 2^(X.Exponent + 52).
    Mantissa = X
    Mantissa.Negative = False
    Mantissa.Exponent = -52
    If IsWhole And Y.Exponent + 52 < 31 Then
        Status = WholePower(Mantissa, X.Exponent + 52, PartsToLong(Y), R)
    Else
        Status = GeneralPower(Mantissa, X.Exponent + 52, Y, R)
    End If
    R.Negative = Negative
    Result = PackDouble(R)
    DoublePower = Status
End Function

' Tells whether a finite non-zero Double is a whole number, and whether it is odd.
Private Sub WholeExponent(Value As FloatParts, IsWhole As Boolean, Odd As Boolean)
    Dim High As Long
    Dim Low As Long
    IsWhole = False
    Odd = False
    If Value.Exponent >= 0 Then
        IsWhole = True
        ' With the lowest bit worth 1, that bit tells; any higher, the number is even.
        If Value.Exponent = 0 Then Odd = ((Value.Low And 1) <> 0)
        Exit Sub
    End If
    If Value.Exponent < -52 Then Exit Sub
    High = Value.High
    Low = Value.Low
    ShiftPairRight High, Low, -Value.Exponent
    ' Whole when moving the significand down and back up loses nothing.
    If -Value.Exponent >= 30 Then
        IsWhole = (Value.Low = 0 And (Value.High And (PowerOfTwo(-Value.Exponent - 30) - 1)) = 0)
    Else
        IsWhole = ((Value.Low And (PowerOfTwo(-Value.Exponent) - 1)) = 0)
    End If
    If IsWhole Then Odd = ((Low And 1) <> 0)
End Sub

' Mantissa ^ Count * 2^(BinaryExponent * Count) for a whole Count below 2^31 in size, by repeated
' squaring in double-double; a negative Count raises the reciprocal, taken first.
Private Function WholePower(Mantissa As FloatParts, ByVal BinaryExponent As Long, ByVal Count As Long, Result As FloatParts) As FloatStatus
    Dim Square As DoubleDouble
    Dim Running As DoubleDouble
    Dim One As DoubleDouble
    Dim Two As FloatParts
    Dim SquareExponent As Long
    Dim RunningExponent As Long
    Dim Remaining As Long
    PartsFromHex "4000000000000000", Two
    PartsFromHex "3FF0000000000000", One.High
    ZeroParts One.Low
    If Count < 0 Then
        DDFromParts Mantissa, Square
        DDDivide One, Square, Square
        If PartsCompare(Square.High, One.High) = FloatLess Then
            DDScale Square, 1
            SquareExponent = -BinaryExponent - 1
        Else
            SquareExponent = -BinaryExponent
        End If
        Remaining = -Count
    Else
        DDFromParts Mantissa, Square
        SquareExponent = BinaryExponent
        Remaining = Count
    End If
    Running = One
    RunningExponent = 0
    Do
        If (Remaining And 1) <> 0 Then
            DDMultiply Running, Square, Running
            RunningExponent = RunningExponent + SquareExponent
            If PartsCompare(Running.High, Two) <> FloatLess Then
                DDScale Running, -1
                RunningExponent = RunningExponent + 1
            End If
        End If
        Remaining = Remaining \ 2
        If Remaining = 0 Then Exit Do
        DDMultiply Square, Square, Square
        SquareExponent = SquareExponent * 2
        If PartsCompare(Square.High, Two) <> FloatLess Then
            DDScale Square, -1
            SquareExponent = SquareExponent + 1
        End If
        ' Past the bound the result is certain to overflow or to round to 0.
        If SquareExponent > ExponentBound Or SquareExponent < -ExponentBound Then
            If SquareExponent > 0 Then RunningExponent = ExponentBound + 1 Else RunningExponent = -ExponentBound - 1
            Exit Do
        End If
    Loop
    If RunningExponent > ExponentBound Then
        Result.Kind = PartsInfinity
        WholePower = FloatOverflow
        Exit Function
    End If
    If RunningExponent < -ExponentBound Then
        ZeroParts Result
        Exit Function
    End If
    DDRoundScaled Running, RunningExponent, Result
    If Result.Kind = PartsInfinity Then WholePower = FloatOverflow
End Function

' Mantissa * 2^BinaryExponent to the power Y for any other exponent: the logarithm by the series of
' atanh, then 2^(y log2 x) split into a whole power of two and e^r, the exponential by its
' series on r / 2^8, squared 8 times.
Private Function GeneralPower(Mantissa As FloatParts, ByVal BinaryExponent As Long, Y As FloatParts, Result As FloatParts) As FloatStatus
    Dim M As FloatParts
    Dim Constant As FloatParts
    Dim Numerator As FloatParts
    Dim Ln2 As DoubleDouble
    Dim S As DoubleDouble
    Dim Z As DoubleDouble
    Dim P As DoubleDouble
    Dim Term As DoubleDouble
    Dim Logarithm As DoubleDouble
    Dim T As DoubleDouble
    Dim R As DoubleDouble
    Dim Denominator As DoubleDouble
    Dim K As FloatParts
    Dim ScaleParts As FloatParts
    Dim Index As Long
    M = Mantissa
    PartsFromHex "3FF6A09E667F3BCD", Constant
    If PartsCompare(M, Constant) = FloatGreater Then
        M.Exponent = M.Exponent - 1
        BinaryExponent = BinaryExponent + 1
    End If
    ' s = (m - 1) / (m + 1); ln m = 2 s (1 + s^2 / 3 + s^4 / 5 + ...).
    PartsFromHex "3FF0000000000000", Constant
    PartsAdd M, Constant, True, FormatDouble, Numerator
    TwoSum M, Constant, Denominator.High, Denominator.Low
    DDFromParts Numerator, S
    DDDivide S, Denominator, S
    DDMultiply S, S, Z
    DDFromHex OddInverseHex(LogTerms), P
    For Index = LogTerms - 1 To 0 Step -1
        DDMultiply P, Z, P
        DDFromHex OddInverseHex(Index), Term
        DDAdd P, Term, P
    Next
    DDMultiply S, P, Logarithm
    DDScale Logarithm, 1
    ' ln x = BinaryExponent * ln 2 + ln m; t = y ln x.
    DDFromHex "3FE62E42FEFA39EF 3C7ABC9E3B39803F", Ln2
    LongToParts BinaryExponent, ScaleParts
    DDMultiplyDouble Ln2, ScaleParts, T
    DDAdd T, Logarithm, Logarithm
    ' An exponent of 2^64 or more decides the result alone: ln x is 0 (x = 1) or at least
    ' about 2^-52 in size, so y ln x is 0 or far beyond the range; working it out would
    ' split y, and the split of a Double above about 2^996 overflows.
    If Y.Exponent + 52 >= 64 Then
        If Logarithm.High.Kind = PartsZero Then
            PartsFromHex "3FF0000000000000", Result
        ElseIf Logarithm.High.Negative <> Y.Negative Then
            ZeroParts Result
        Else
            Result.Kind = PartsInfinity
            GeneralPower = FloatOverflow
        End If
        Exit Function
    End If
    DDMultiplyDouble Logarithm, Y, T
    PartsFromHex "408F400000000000", Constant
    If PartsCompare(T.High, Constant) = FloatGreater Then
        Result.Kind = PartsInfinity
        GeneralPower = FloatOverflow
        Exit Function
    End If
    Constant.Negative = True
    If PartsCompare(T.High, Constant) = FloatLess Then
        ZeroParts Result
        Exit Function
    End If
    ' k = t / ln 2 rounded to a whole number (adding and taking away 1.5 * 2^52).
    PartsFromHex "3FF71547652B82FE", Constant
    PartsMultiply T.High, Constant, FormatDouble, K
    PartsFromHex "4338000000000000", Constant
    PartsAdd K, Constant, False, FormatDouble, K
    PartsAdd K, Constant, True, FormatDouble, K
    ' r = t - k ln 2, then e^r from its series on r / 2^8.
    DDMultiplyDouble Ln2, K, R
    DDNegate R, R
    DDAdd T, R, R
    DDScale R, -ExpHalvings
    DDFromHex FactorialInverseHex(ExpTerms), P
    For Index = ExpTerms - 1 To 0 Step -1
        DDMultiply P, R, P
        DDFromHex FactorialInverseHex(Index), Term
        DDAdd P, Term, P
    Next
    For Index = 1 To ExpHalvings
        DDMultiply P, P, P
    Next
    DDRoundScaled P, PartsToLong(K), Result
    If Result.Kind = PartsInfinity Then GeneralPower = FloatOverflow
End Function

' ---------------------------------------------------------------------------------------
' Decimal digits
' ---------------------------------------------------------------------------------------

' A Long from 0 up as decimal digits.
Private Function LongDigits(ByVal Value As Long) As String
    Dim Text As String
    Do
        Text = ChrW$(48 + Value Mod 10) & Text
        Value = Value \ 10
    Loop While Value > 0
    LongDigits = Text
End Function

' The decimal digits of a whole number (at least one digit).
Private Function BigToDigits(Limbs() As Long, ByVal Count As Long) As String
    Dim Work() As Long
    Dim WorkCount As Long
    Dim Groups() As Long
    Dim GroupCount As Long
    Dim Index As Long
    Dim Text As String
    Dim Group As Long
    Dim Position As Long
    Dim Digit As Long
    If Count = 0 Then
        BigToDigits = "0"
        Exit Function
    End If
    ReDim Work(0 To Count)
    For Index = 0 To Count - 1
        Work(Index) = Limbs(Index)
    Next
    WorkCount = Count
    ReDim Groups(0 To Count * 2 + 1)
    Do While WorkCount > 0
        Groups(GroupCount) = BigDivideSmall(Work, WorkCount, 10000)
        GroupCount = GroupCount + 1
    Loop
    Text = Space$(GroupCount * 4)
    Position = 1
    For Index = GroupCount - 1 To 0 Step -1
        Group = Groups(Index)
        For Digit = 3 To 0 Step -1
            Mid$(Text, Position + Digit, 1) = ChrW$(48 + Group Mod 10)
            Group = Group \ 10
        Next
        Position = Position + 4
    Next
    Position = 1
    Do While Position < Len(Text)
        If Mid$(Text, Position, 1) <> "0" Then Exit Do
        Position = Position + 1
    Loop
    BigToDigits = Mid$(Text, Position)
End Function

' The exact decimal digits of a finite non-zero value's size, and the power of ten of the
' first digit.
Private Sub ExactDigits(Value As FloatParts, Digits As String, Point As Long)
    Dim Limbs() As Long
    Dim Count As Long
    Dim Shifted() As Long
    Dim Index As Long
    ReDim Limbs(0 To 6)
    Count = SignificandLimbs(Value, 0, Limbs)
    If Value.Exponent >= 0 Then
        ReDim Shifted(0 To Count + Value.Exponent \ LimbBits + 2)
        Count = LimbsShiftLeft(Limbs, Count, Value.Exponent, Shifted)
        Digits = BigToDigits(Shifted, Count)
        Point = Len(Digits) - 1
    Else
        ' m * 2^-k = m * 5^k / 10^k.
        For Index = 1 To (-Value.Exponent) \ 6
            BigMultiplyAdd Limbs, Count, 15625, 0
        Next
        For Index = 1 To (-Value.Exponent) Mod 6
            BigMultiplyAdd Limbs, Count, 5, 0
        Next
        Digits = BigToDigits(Limbs, Count)
        Point = Len(Digits) - 1 + Value.Exponent
    End If
End Sub

' Rounds a digit string to Count digits: half up, or ties to even when TiesToEven. Point
' (the power of ten of the first digit) grows by one when the rounding carries out of the
' first digit. Count 0 rounds the whole string to 0 or to a single 1 one place higher.
Private Function RoundDigits(Digits As String, ByVal Count As Long, ByVal TiesToEven As Boolean, Point As Long) As String
    Dim Kept As String
    Dim Following As Long
    Dim Up As Boolean
    Dim Position As Long
    Dim Rest As Boolean
    If Len(Digits) <= Count Then
        RoundDigits = Digits
        Exit Function
    End If
    Kept = Left$(Digits, Count)
    Following = AscW(Mid$(Digits, Count + 1, 1)) - 48
    If Following > 5 Then
        Up = True
    ElseIf Following = 5 Then
        If Not TiesToEven Then
            Up = True
        Else
            For Position = Count + 2 To Len(Digits)
                If Mid$(Digits, Position, 1) <> "0" Then
                    Rest = True
                    Exit For
                End If
            Next
            If Rest Then
                Up = True
            ElseIf Count > 0 Then
                Up = (((AscW(Right$(Kept, 1)) - 48) Mod 2) = 1)
            End If
        End If
    End If
    If Not Up Then
        If Count = 0 Then Kept = "0"
        RoundDigits = Kept
        Exit Function
    End If
    Position = Count
    Do While Position >= 1
        If Mid$(Kept, Position, 1) <> "9" Then Exit Do
        Mid$(Kept, Position, 1) = "0"
        Position = Position - 1
    Loop
    If Position = 0 Then
        Kept = "1" & Kept
        If Count > 0 Then Kept = Left$(Kept, Count)
        Point = Point + 1
    Else
        Mid$(Kept, Position, 1) = ChrW$(AscW(Mid$(Kept, Position, 1)) + 1)
    End If
    RoundDigits = Kept
End Function

' The digit string without its zeros at the end (at least one digit).
Private Function TrimZeros(Digits As String) As String
    Dim Last As Long
    Last = Len(Digits)
    Do While Last > 1
        If Mid$(Digits, Last, 1) <> "0" Then Exit Do
        Last = Last - 1
    Loop
    TrimZeros = Left$(Digits, Last)
End Function

' A value as CStr's text (VarBstrFromR8): see DoubleToText. Zero is "0", also a negative
' zero, as VB6 writes it (the 64-bit oleaut32 writes "-0"; Target-Design 8.4). An infinity
' is "inf" or "-inf", a NaN "nan", "-nan", "-nan(ind)" for the default NaN, or "nan(snan)"
' for a signalling one, as the 64-bit oleaut32 writes them.
Private Function PartsToText(Value As FloatParts, ByVal Digits As Long, DecimalSign As String) As String
    Dim Text As String
    Dim Point As Long
    Dim Unrounded As Long
    Dim Sign As String
    If Digits < 1 Then Digits = 1
    If Value.Negative Then Sign = "-"
    Select Case Value.Kind
    Case PartsZero
        PartsToText = "0"
        Exit Function
    Case PartsInfinity
        PartsToText = Sign & "inf"
        Exit Function
    Case PartsNaN
        If (Value.High And QuietBit) = 0 Then
            PartsToText = Sign & "nan(snan)"
        ElseIf Value.Negative And Value.High = QuietBit And Value.Low = 0 Then
            PartsToText = "-nan(ind)"
        Else
            PartsToText = Sign & "nan"
        End If
        Exit Function
    End Select
    ExactDigits Value, Text, Point
    Unrounded = Point
    Text = TrimZeros(RoundDigits(Text, Digits, False, Point))
    PartsToText = Sign & FormatDigits(Text, Unrounded, Point, Digits, DecimalSign)
End Function

' Digits (no zeros at the end) with the power of ten Point of the first digit, written as
' VarBstrFromR8 writes them: the exponent form when the unrounded value has more than
' Precision whole digits (16 or more for a Double's 15: its first digit, Unrounded, is at
' 10^Precision or above), or when the plain form would need more than Precision decimal
' places.
Private Function FormatDigits(Digits As String, ByVal Unrounded As Long, ByVal Point As Long, ByVal Precision As Long, DecimalSign As String) As String
    Dim Text As String
    Dim Power As String
    If Unrounded < Precision And Len(Digits) - Point - 1 <= Precision Then
        If Point < 0 Then
            FormatDigits = "0" & DecimalSign & String$(-Point - 1, "0") & Digits
        ElseIf Len(Digits) <= Point + 1 Then
            FormatDigits = Digits & String$(Point + 1 - Len(Digits), "0")
        Else
            FormatDigits = Left$(Digits, Point + 1) & DecimalSign & Mid$(Digits, Point + 2)
        End If
        Exit Function
    End If
    Text = Left$(Digits, 1)
    If Len(Digits) > 1 Then Text = Text & DecimalSign & Mid$(Digits, 2)
    Power = LongDigits(Abs(Point))
    If Len(Power) < 2 Then Power = "0" & Power
    If Point < 0 Then
        FormatDigits = Text & "E-" & Power
    Else
        FormatDigits = Text & "E+" & Power
    End If
End Function

' The whole number Digits * 10^Power10 (sign Negative) rounded once to the format.
' Returns FloatOverflow when it rounds beyond the largest finite value.
Private Function ScaledToParts(Digits() As Long, ByVal Count As Long, ByVal Power10 As Long, ByVal Negative As Boolean, ByVal Target As Long, Result As FloatParts) As FloatStatus
    Dim Bits As Long
    Dim Work() As Long
    Dim WorkCount As Long
    Dim Power() As Long
    Dim PowerCount As Long
    Dim Quotient() As Long
    Dim QuotientCount As Long
    Dim Shift As Long
    Dim Index As Long
    Dim Certain As Boolean
    Count = LimbsTrim(Digits, Count)
    Bits = LimbsBitLength(Digits, Count)
    Result.Negative = Negative
    If Count = 0 Then
        ZeroParts Result
        Result.Negative = Negative
        Exit Function
    End If
    If Power10 >= 0 Then
        ' The value is at least 10^Power10 and at least 2^(Bits - 1 + 3 Power10): certain
        ' to overflow past 2^1100. Tested in two steps, so that 3 Power10 stays a Long.
        If Power10 > 1100 Then
            Certain = True
        Else
            Certain = (Bits - 1 + 3 * Power10 > 1100)
        End If
        If Certain Then
            Result.Kind = PartsInfinity
            ScaledToParts = FloatOverflow
            Exit Function
        End If
        ReDim Work(0 To Count + 8)
        For Index = 0 To Count - 1
            Work(Index) = Digits(Index)
        Next
        WorkCount = Count
        For Index = 1 To Power10 \ 4
            BigMultiplyAdd Work, WorkCount, 10000, 0
        Next
        For Index = 1 To Power10 Mod 4
            BigMultiplyAdd Work, WorkCount, 10, 0
        Next
        Call RoundExact(Work, WorkCount, 0, Negative, False, Target, Result)
    Else
        ' The value is below 2^(Bits + 3 Power10), which is at most 2^(Bits + Power10):
        ' certain to round to 0 below 2^-1200. Tested in two steps, as above.
        If Power10 < -1200 - Bits Then
            Certain = True
        Else
            Certain = (Bits + 3 * Power10 < -1200)
        End If
        If Certain Then
            ZeroParts Result
            Result.Negative = Negative
            Exit Function
        End If
        ReDim Power(0 To 8)
        Power(0) = 1
        PowerCount = 1
        For Index = 1 To (-Power10) \ 4
            BigMultiplyAdd Power, PowerCount, 10000, 0
        Next
        For Index = 1 To (-Power10) Mod 4
            BigMultiplyAdd Power, PowerCount, 10, 0
        Next
        ' Digits * 2^Shift / 10^-Power10 has 66 or 67 bits: enough for any rounding.
        Shift = 67 + LimbsBitLength(Power, PowerCount) - Bits
        If Shift >= 0 Then
            ReDim Work(0 To Count + Shift \ LimbBits + 2)
            WorkCount = LimbsShiftLeft(Digits, Count, Shift, Work)
        Else
            ReDim Work(0 To Count)
            For Index = 0 To Count - 1
                Work(Index) = Digits(Index)
            Next
            WorkCount = Count
            Quotient = Power
            ReDim Power(0 To PowerCount + (-Shift) \ LimbBits + 2)
            PowerCount = LimbsShiftLeft(Quotient, PowerCount, -Shift, Power)
        End If
        BigDivide Work, WorkCount, Power, PowerCount, Quotient, QuotientCount
        Call RoundExact(Quotient, QuotientCount, -Shift, Negative, WorkCount > 0, Target, Result)
    End If
    If Result.Kind = PartsInfinity Then ScaledToParts = FloatOverflow
End Function

' Reads decimal text into a value of the format (see TextToDouble).
Private Function TextToParts(Text As String, ByVal Target As Long, Result As FloatParts) As FloatStatus
    Dim Position As Long
    Dim Code As Long
    Dim Negative As Boolean
    Dim Digits() As Long
    Dim Count As Long
    Dim DigitCount As Long
    Dim Power10 As Long
    Dim SeenPoint As Boolean
    Dim SeenDigit As Boolean
    Dim More As Boolean
    Dim Exponent As Long
    Dim ExponentNegative As Boolean
    Dim ExponentDigits As Long
    Dim BigExponent As Whole
    Dim BigDigits As Long
    Dim Ten As Whole
    Dim Piece As Whole
    Dim Total As Whole
    Dim Bound As Whole
    ZeroParts Result
    Position = 1
    If Len(Text) > 0 Then
        Code = AscW(Left$(Text, 1))
        If Code = 45 Or Code = 43 Then
            Negative = (Code = 45)
            Position = 2
        End If
    End If
    ReDim Digits(0 To 8)
    ' The mantissa: digits and at most one point. Leading zeros are skipped; beyond the
    ' kept digits only whether any digit is not 0 matters.
    Do While Position <= Len(Text)
        Code = AscW(Mid$(Text, Position, 1))
        If Code >= 48 And Code <= 57 Then
            SeenDigit = True
            If DigitCount < KeptDigits Then
                If DigitCount > 0 Or Code > 48 Then
                    BigMultiplyAdd Digits, Count, 10, Code - 48
                    DigitCount = DigitCount + 1
                    If SeenPoint Then Power10 = Power10 - 1
                ElseIf SeenPoint Then
                    Power10 = Power10 - 1
                End If
            Else
                If Code > 48 Then More = True
                If Not SeenPoint Then Power10 = Power10 + 1
            End If
        ElseIf Code = 46 And Not SeenPoint Then
            SeenPoint = True
        Else
            Exit Do
        End If
        Position = Position + 1
    Loop
    If Not SeenDigit Then
        TextToParts = FloatTypeMismatch
        Exit Function
    End If
    ' The exponent: E or D, an optional sign, at least one digit.
    If Position <= Len(Text) Then
        Code = AscW(Mid$(Text, Position, 1))
        If Code <> 69 And Code <> 101 And Code <> 68 And Code <> 100 Then
            TextToParts = FloatTypeMismatch
            Exit Function
        End If
        Position = Position + 1
        If Position <= Len(Text) Then
            Code = AscW(Mid$(Text, Position, 1))
            If Code = 45 Or Code = 43 Then
                ExponentNegative = (Code = 45)
                Position = Position + 1
            End If
        End If
        Do While Position <= Len(Text)
            Code = AscW(Mid$(Text, Position, 1))
            If Code < 48 Or Code > 57 Then
                TextToParts = FloatTypeMismatch
                Exit Function
            End If
            If Exponent < 100000000 Then
                Exponent = Exponent * 10 + Code - 48
            ElseIf BigDigits < 4 Then
                ' From the tenth significant digit on, the exponent is held in a Whole.
                ' At 13 digits it is at least 10^12, which decides the result whatever
                ' Power10 is, so further digits are not needed.
                If BigDigits = 0 Then BigExponent = WholeFromLong(Exponent)
                Ten = WholeFromLong(10)
                Call WholeMultiply(BigExponent, Ten, BigExponent)
                Piece = WholeFromLong(Code - 48)
                Call WholeAdd(BigExponent, Piece, BigExponent)
                BigDigits = BigDigits + 1
            End If
            ExponentDigits = ExponentDigits + 1
            Position = Position + 1
        Loop
        If ExponentDigits = 0 Then
            TextToParts = FloatTypeMismatch
            Exit Function
        End If
    End If
    If More Then
        BigMultiplyAdd Digits, Count, 10, 1
        Power10 = Power10 - 1
    End If
    If ExponentNegative Then Exponent = -Exponent
    If BigDigits = 0 And Power10 <= Two30 And Power10 >= -Two30 Then
        ' Both are below 2^30 in size, so the sum stays a Long.
        Power10 = Power10 + Exponent
    Else
        ' The sum in a Whole, held within 2^30 in size: beyond that the value certainly
        ' overflows or rounds to 0 (ScaledToParts).
        If BigDigits = 0 Then BigExponent = WholeFromLong(Exponent)
        Total = WholeFromLong(Power10)
        If ExponentNegative And BigDigits > 0 Then
            Call WholeSubtract(Total, BigExponent, Total)
        Else
            Call WholeAdd(Total, BigExponent, Total)
        End If
        Bound = WholeFromLong(Two30)
        If WholeCompare(Total, Bound) > 0 Then
            Power10 = Two30
        Else
            Bound = WholeFromLong(-Two30)
            If WholeCompare(Total, Bound) < 0 Then
                Power10 = -Two30
            Else
                Call WholeToLong(Total, Power10)
            End If
        End If
    End If
    TextToParts = ScaledToParts(Digits, Count, Power10, Negative, Target, Result)
End Function

' ---------------------------------------------------------------------------------------
' Decimal
' ---------------------------------------------------------------------------------------

' The exact value of a Decimal rounded once to the format. Error 5 (and zero) for a record
' that is no Decimal: Places outside 0 to 28 or High beyond 32 bits, as oleaut32 refuses
' such a value with E_INVALIDARG, which VB6 reports as error 5.
Private Function DecimalToParts(Value As DecimalValue, ByVal Target As Long, Result As FloatParts) As FloatStatus
    Dim Pieces(0 To 7) As Long
    Dim Limbs(0 To 9) As Long
    Dim Count As Long
    ZeroParts Result
    If Value.Places < 0 Or Value.Places > 28 Then
        DecimalToParts = FloatInvalidCall
        Exit Function
    End If
    WholePieces Value.Low, Pieces, 0
    WholePieces Value.High, Pieces, 4
    If Pieces(6) <> 0 Or Pieces(7) <> 0 Then
        DecimalToParts = FloatInvalidCall
        Exit Function
    End If
    Count = PiecesToLimbs(Pieces, 8, Limbs)
    Call ScaledToParts(Limbs, Count, -Value.Places, Value.Negative, Target, Result)
End Function

' A value as a Decimal: rounded to Digits significant digits, then to at most 28 decimal
' places, ties to even each time; the smallest scale that holds the result. Error 6 for a
' NaN, an infinity or a result of more than 96 bits.
Private Function PartsToDecimal(Value As FloatParts, ByVal Digits As Long, Result As DecimalValue) As FloatStatus
    Dim Text As String
    Dim Point As Long
    Dim Places As Long
    Dim Limbs() As Long
    Dim Count As Long
    Dim Position As Long
    Dim Pattern(0 To 8) As Long
    If Value.Kind = PartsNaN Or Value.Kind = PartsInfinity Then
        PartsToDecimal = FloatOverflow
        Exit Function
    End If
    Result.Negative = False
    Result.Places = 0
    Result.High = WholeFromLong(0)
    Result.Low = WholeFromLong(0)
    If Value.Kind = PartsZero Then Exit Function
    ExactDigits Value, Text, Point
    Text = TrimZeros(RoundDigits(Text, Digits, True, Point))
    Places = Len(Text) - 1 - Point
    If Places > 28 Then
        ' Round to 28 decimal places: keep the digits down to the 28th place. A value
        ' below half of 10^-28 has no digit there and rounds to 0.
        If Len(Text) - (Places - 28) < 0 Then Exit Function
        Text = RoundDigits(Text, Len(Text) - (Places - 28), True, Point)
        If Text = "0" Then Exit Function
        Text = TrimZeros(Text)
        Places = Len(Text) - 1 - Point
    End If
    If Places < 0 Then
        Text = Text & String$(-Places, "0")
        Places = 0
    End If
    ' The digits as a whole number; it must fit 96 bits.
    ReDim Limbs(0 To 8)
    For Position = 1 To Len(Text)
        BigMultiplyAdd Limbs, Count, 10, AscW(Mid$(Text, Position, 1)) - 48
        If LimbsBitLength(Limbs, Count) > 96 Then
            PartsToDecimal = FloatOverflow
            Exit Function
        End If
    Next
    LimbsTwosComplement Limbs, Count, False, Pattern
    Result.Low = LimbsToWholeBits(Pattern, 9, 0)
    Result.High = LimbsToWholeBits(Pattern, 9, 64)
    Result.Places = Places
    Result.Negative = Value.Negative
End Function
