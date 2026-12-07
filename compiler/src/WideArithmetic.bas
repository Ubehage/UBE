Attribute VB_Name = "WideArithmetic"
' Exact 128-bit whole numbers for the constant folder (Target-Design 6.8 and 6.10).
'
' A whole-number intermediate beyond 64 bits goes on exactly in 128 bits (language-spec
' 3.10, 3.11). Neither build's Whole holds 128 bits (the seed's holds a Decimal of 96
' bits, the UBE build's a LongLong), so a 128-bit value is a record of two Wholes: High,
' the signed upper 64 bits, and Low, the lower 64 bits as raw bits. SoftFloat's
' WholePairToDouble and DoubleToWholePair take the same two halves.
'
' The arithmetic works on the 16 bytes of the value, held in Longs, so that no
' intermediate leaves the Long range in either build; the halves are split and joined
' through their hex text, one Whole operation each. Every operation that fails returns
' False and leaves its result as it was, as Whole's operations do.
Option Explicit

' An exact whole number from -2^127 to 2^127 - 1.
Public Type Wide
    High As Whole
    Low As Whole
End Type

' The number of bytes of a value, and of a product before its range is checked.
Private Const ValueBytes As Long = 16
Private Const ProductBytes As Long = 32

' A 64-bit whole number as 128 bits.
Public Function WideFromWhole(Value As Whole) As Wide
    WideFromWhole.Low = Value
    If WholeCompare(Value, WholeFromLong(0)) < 0 Then
        WideFromWhole.High = WholeFromLong(-1)
    Else
        WideFromWhole.High = WholeFromLong(0)
    End If
End Function

' The value as a 64-bit whole number. Returns False, leaving Result unchanged, when it
' does not fit 64 bits.
Public Function WideToWhole(Value As Wide, Result As Whole) As Boolean
    Dim Extension As Wide
    Extension = WideFromWhole(Value.Low)
    If WholeCompare(Extension.High, Value.High) <> 0 Then Exit Function
    Result = Value.Low
    WideToWhole = True
End Function

' A + B. Returns False, leaving Result unchanged, when the sum does not fit 128 bits.
Public Function WideAdd(A As Wide, B As Wide, Result As Wide) As Boolean
    Dim X(0 To 15) As Long, Y(0 To 15) As Long, Z(0 To 15) As Long
    ToBytes A, X
    ToBytes B, Y
    AddBytes X, Y, Z, ValueBytes
    ' Two operands of one sign and a sum of the other: the sum does not fit.
    If IsNegative(X) = IsNegative(Y) And IsNegative(Z) <> IsNegative(X) Then Exit Function
    Result = FromBytes(Z)
    WideAdd = True
End Function

' A - B. Returns False, leaving Result unchanged, when the difference does not fit 128
' bits.
Public Function WideSubtract(A As Wide, B As Wide, Result As Wide) As Boolean
    Dim X(0 To 15) As Long, Y(0 To 15) As Long, Z(0 To 15) As Long
    ToBytes A, X
    ToBytes B, Y
    SubtractBytes X, Y, Z, ValueBytes
    ' Operands of different signs and a difference with the sign of B: it does not fit.
    If IsNegative(X) <> IsNegative(Y) And IsNegative(Z) <> IsNegative(X) Then Exit Function
    Result = FromBytes(Z)
    WideSubtract = True
End Function

' A * B. Returns False, leaving Result unchanged, when the product does not fit 128 bits:
' it is worked out on the magnitudes, and a magnitude of 2^127 fits only a negative
' product.
Public Function WideMultiply(A As Wide, B As Wide, Result As Wide) As Boolean
    Dim X(0 To 15) As Long, Y(0 To 15) As Long
    Dim P(0 To 31) As Long, Z(0 To 15) As Long
    Dim Negative As Boolean
    Dim I As Long, J As Long, Carry As Long
    ToBytes A, X
    ToBytes B, Y
    Negative = (IsNegative(X) <> IsNegative(Y))
    MakeMagnitude X
    MakeMagnitude Y
    ' Each sum of products stays below 16 * 255 * 255 before the carries are taken.
    For I = 0 To ValueBytes - 1
        If X(I) <> 0 Then
            For J = 0 To ValueBytes - 1
                P(I + J) = P(I + J) + X(I) * Y(J)
            Next
        End If
    Next
    For I = 0 To ProductBytes - 1
        P(I) = P(I) + Carry
        Carry = P(I) \ 256
        P(I) = P(I) And 255
    Next
    For I = ValueBytes To ProductBytes - 1
        If P(I) <> 0 Then Exit Function
    Next
    For I = 0 To ValueBytes - 1
        Z(I) = P(I)
    Next
    If Not MagnitudeFits(Z, Negative) Then Exit Function
    If Negative Then NegateBytes Z
    Result = FromBytes(Z)
    WideMultiply = True
End Function

' A \ B, truncated toward zero. Returns False, leaving Result unchanged, when B is 0 or
' the quotient does not fit (-2^127 \ -1). The caller tells the two apart by testing B.
Public Function WideDivide(A As Wide, B As Wide, Result As Wide) As Boolean
    Dim Quotient As Wide, Remainder As Wide
    If Not DivideWithRemainder(A, B, Quotient, Remainder) Then Exit Function
    Result = Quotient
    WideDivide = True
End Function

' A Mod B, with the sign of A, as VB6's Mod. Returns False, leaving Result unchanged,
' when B is 0, and for -2^127 Mod -1, whose quotient does not fit (as WholeModulo).
Public Function WideModulo(A As Wide, B As Wide, Result As Wide) As Boolean
    Dim Quotient As Wide, Remainder As Wide
    If Not DivideWithRemainder(A, B, Quotient, Remainder) Then Exit Function
    Result = Remainder
    WideModulo = True
End Function

' -A. Returns False, leaving Result unchanged, for -2^127.
Public Function WideNegate(A As Wide, Result As Wide) As Boolean
    Dim X(0 To 15) As Long
    Dim WasNegative As Boolean
    ToBytes A, X
    WasNegative = IsNegative(X)
    NegateBytes X
    ' Only -2^127 is its own negation among the negative values.
    If WasNegative And IsNegative(X) Then Exit Function
    Result = FromBytes(X)
    WideNegate = True
End Function

' -1 when A < B, 0 when they are equal, 1 when A > B.
Public Function WideCompare(A As Wide, B As Wide) As Long
    Dim Order As Long
    Dim SignBit As Whole
    Order = WholeCompare(A.High, B.High)
    If Order = 0 Then
        ' The low halves are compared as unsigned numbers: with their top bits flipped,
        ' the signed order is the unsigned one.
        SignBit = WholeShiftLeft(WholeFromLong(1), 63)
        Order = WholeCompare(WholeXor(A.Low, SignBit), WholeXor(B.Low, SignBit))
    End If
    WideCompare = Order
End Function

' The bitwise And of the 128 bits of A and B.
Public Function WideAnd(A As Wide, B As Wide) As Wide
    WideAnd.High = WholeAnd(A.High, B.High)
    WideAnd.Low = WholeAnd(A.Low, B.Low)
End Function

' The bitwise Or of the 128 bits of A and B.
Public Function WideOr(A As Wide, B As Wide) As Wide
    WideOr.High = WholeOr(A.High, B.High)
    WideOr.Low = WholeOr(A.Low, B.Low)
End Function

' The bitwise Xor of the 128 bits of A and B.
Public Function WideXor(A As Wide, B As Wide) As Wide
    WideXor.High = WholeXor(A.High, B.High)
    WideXor.Low = WholeXor(A.Low, B.Low)
End Function

' The 128 bits of A inverted.
Public Function WideNot(A As Wide) As Wide
    WideNot.High = WholeNot(A.High)
    WideNot.Low = WholeNot(A.Low)
End Function

' Works out the quotient truncated toward zero and the remainder with the sign of the
' dividend, by long division on the magnitudes, one bit at a time. Returns False when B
' is 0 or the quotient does not fit (-2^127 \ -1).
Private Function DivideWithRemainder(A As Wide, B As Wide, Quotient As Wide, Remainder As Wide) As Boolean
    Dim X(0 To 15) As Long, Y(0 To 15) As Long
    Dim Q(0 To 15) As Long, R(0 To 15) As Long, Difference(0 To 15) As Long
    Dim DividendNegative As Boolean, QuotientNegative As Boolean
    Dim Bit As Long, Index As Long
    ToBytes A, X
    ToBytes B, Y
    If IsZero(Y) Then Exit Function
    DividendNegative = IsNegative(X)
    QuotientNegative = (DividendNegative <> IsNegative(Y))
    MakeMagnitude X
    MakeMagnitude Y
    For Bit = 8 * ValueBytes - 1 To 0 Step -1
        ' R = 2 * R plus the next bit of the dividend's magnitude; R stays below the
        ' divisor's magnitude, so it never passes 2^128.
        ShiftUpOne R
        Index = Bit \ 8
        If (X(Index) And Power2(Bit - 8 * Index)) <> 0 Then R(0) = R(0) Or 1
        If Not UnsignedBelow(R, Y) Then
            SubtractBytes R, Y, Difference, ValueBytes
            CopyBytes Difference, R
            Q(Index) = Q(Index) Or Power2(Bit - 8 * Index)
        End If
    Next
    If Not MagnitudeFits(Q, QuotientNegative) Then Exit Function
    If QuotientNegative Then NegateBytes Q
    If DividendNegative Then NegateBytes R
    Quotient = FromBytes(Q)
    Remainder = FromBytes(R)
    DivideWithRemainder = True
End Function

' The 16 bytes of a value, the lowest first, each from 0 to 255.
Private Sub ToBytes(Value As Wide, Bytes() As Long)
    HalfToBytes Value.Low, Bytes, 0
    HalfToBytes Value.High, Bytes, 8
End Sub

' The value of 16 bytes, the lowest first.
Private Function FromBytes(Bytes() As Long) As Wide
    FromBytes.Low = BytesToHalf(Bytes, 0)
    FromBytes.High = BytesToHalf(Bytes, 8)
End Function

' Writes the 8 bytes of a 64-bit half into Bytes(First) to Bytes(First + 7), read from
' its hex text.
Private Sub HalfToBytes(Half As Whole, Bytes() As Long, ByVal First As Long)
    Dim Text As String
    Dim Index As Long, Position As Long
    Text = WholeToHex(Half)
    Text = String$(16 - Len(Text), "0") & Text
    For Index = 0 To 7
        Position = 15 - 2 * Index
        Bytes(First + Index) = 16 * HexDigit(Mid$(Text, Position, 1)) + HexDigit(Mid$(Text, Position + 1, 1))
    Next
End Sub

' The 64-bit half held in Bytes(First) to Bytes(First + 7), joined through its hex text.
Private Function BytesToHalf(Bytes() As Long, ByVal First As Long) As Whole
    Dim Text As String
    Dim Index As Long, Digits As String
    Dim Half As Whole
    Text = "&H" & String$(16, "0")
    For Index = 0 To 7
        Digits = Hex$(Bytes(First + Index))
        Mid$(Text, 19 - 2 * Index - Len(Digits), Len(Digits)) = Digits
    Next
    ' Sixteen hex digits always fit 64 bits.
    If WholeFromText(Text, Half) Then BytesToHalf = Half
End Function

' The value of one hex digit, as WholeToHex writes it.
Private Function HexDigit(Digit As String) As Long
    Dim Code As Long
    Code = AscW(Digit)
    If Code >= 65 Then
        HexDigit = Code - 55
    Else
        HexDigit = Code - 48
    End If
End Function

' Z = X + Y over Count bytes, the carry out of the top dropped.
Private Sub AddBytes(X() As Long, Y() As Long, Z() As Long, ByVal Count As Long)
    Dim Index As Long, Sum As Long, Carry As Long
    For Index = 0 To Count - 1
        Sum = X(Index) + Y(Index) + Carry
        Z(Index) = Sum And 255
        Carry = Sum \ 256
    Next
End Sub

' Z = X - Y over Count bytes, the borrow out of the top dropped.
Private Sub SubtractBytes(X() As Long, Y() As Long, Z() As Long, ByVal Count As Long)
    Dim Index As Long, Difference As Long, Borrow As Long
    For Index = 0 To Count - 1
        Difference = X(Index) - Y(Index) - Borrow
        If Difference < 0 Then
            Z(Index) = Difference + 256
            Borrow = 1
        Else
            Z(Index) = Difference
            Borrow = 0
        End If
    Next
End Sub

' Replaces 16 bytes by their two's complement.
Private Sub NegateBytes(Bytes() As Long)
    Dim Index As Long, Sum As Long, Carry As Long
    Carry = 1
    For Index = 0 To ValueBytes - 1
        Sum = (255 - Bytes(Index)) + Carry
        Bytes(Index) = Sum And 255
        Carry = Sum \ 256
    Next
End Sub

' Replaces a value's 16 bytes by its magnitude as an unsigned number; -2^127 gives 2^127.
Private Sub MakeMagnitude(Bytes() As Long)
    If IsNegative(Bytes) Then NegateBytes Bytes
End Sub

' Tells whether an unsigned magnitude fits a 128-bit value of the given sign: below 2^127,
' or exactly 2^127 for a negative value.
Private Function MagnitudeFits(Bytes() As Long, ByVal Negative As Boolean) As Boolean
    Dim Index As Long
    If Bytes(ValueBytes - 1) < 128 Then
        MagnitudeFits = True
        Exit Function
    End If
    If Not Negative Or Bytes(ValueBytes - 1) <> 128 Then Exit Function
    For Index = 0 To ValueBytes - 2
        If Bytes(Index) <> 0 Then Exit Function
    Next
    MagnitudeFits = True
End Function

' Tells whether 16 bytes hold a negative value.
Private Function IsNegative(Bytes() As Long) As Boolean
    IsNegative = (Bytes(ValueBytes - 1) >= 128)
End Function

' Tells whether all 16 bytes are 0.
Private Function IsZero(Bytes() As Long) As Boolean
    Dim Index As Long
    For Index = 0 To ValueBytes - 1
        If Bytes(Index) <> 0 Then Exit Function
    Next
    IsZero = True
End Function

' Tells whether the unsigned number X is below the unsigned number Y.
Private Function UnsignedBelow(X() As Long, Y() As Long) As Boolean
    Dim Index As Long
    For Index = ValueBytes - 1 To 0 Step -1
        If X(Index) <> Y(Index) Then
            UnsignedBelow = (X(Index) < Y(Index))
            Exit Function
        End If
    Next
End Function

' Doubles an unsigned number of 16 bytes; the top bit is dropped.
Private Sub ShiftUpOne(Bytes() As Long)
    Dim Index As Long
    For Index = ValueBytes - 1 To 1 Step -1
        Bytes(Index) = ((Bytes(Index) * 2) And 255) Or (Bytes(Index - 1) \ 128)
    Next
    Bytes(0) = (Bytes(0) * 2) And 255
End Sub

' Copies 16 bytes.
Private Sub CopyBytes(Source() As Long, Target() As Long)
    Dim Index As Long
    For Index = 0 To ValueBytes - 1
        Target(Index) = Source(Index)
    Next
End Sub

' 2 to the power of a bit number from 0 to 7.
Private Function Power2(ByVal Bit As Long) As Long
    Select Case Bit
    Case 0: Power2 = 1
    Case 1: Power2 = 2
    Case 2: Power2 = 4
    Case 3: Power2 = 8
    Case 4: Power2 = 16
    Case 5: Power2 = 32
    Case 6: Power2 = 64
    Case Else: Power2 = 128
    End Select
End Function
