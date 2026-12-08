Attribute VB_Name = "WholeNumber"
' Exact 64-bit whole numbers for the compiler's own use (constants, literals,
' sizes). VB6 has no 64-bit type, so a value is held as four 16-bit pieces in
' Longs, lowest first, in two's complement. Every operation uses only Long
' arithmetic that stays inside the Long range, so it means the same in VB6
' and in UBE (lang-doc/compiler-source.md, rules 1 and 2).
Option Explicit

Public Type Whole
    P0 As Long
    P1 As Long
    P2 As Long
    P3 As Long
End Type

Private Const PieceBase As Long = 65536&
Private Const PieceMask As Long = 65535&
Private Const SignBit As Long = 32768&

' A Whole holding V.
Public Sub WholeFromLong(ByVal V As Long, R As Whole)
    R.P0 = V And PieceMask
    R.P1 = (V And &H7FFF0000&) \ PieceBase
    If V < 0& Then
        R.P1 = R.P1 Or SignBit
        R.P2 = PieceMask
        R.P3 = PieceMask
    Else
        R.P2 = 0&
        R.P3 = 0&
    End If
End Sub

Public Function WholeIsNegative(A As Whole) As Boolean
    WholeIsNegative = (A.P3 And SignBit) <> 0&
End Function

Public Function WholeIsZero(A As Whole) As Boolean
    WholeIsZero = (A.P0 = 0&) And (A.P1 = 0&) And (A.P2 = 0&) And (A.P3 = 0&)
End Function

' -1, 0 or 1 as A is less than, equal to or greater than B (signed).
Public Function WholeCompare(A As Whole, B As Whole) As Long
    Dim NegativeA As Boolean
    Dim NegativeB As Boolean
    NegativeA = WholeIsNegative(A)
    NegativeB = WholeIsNegative(B)
    If NegativeA And Not NegativeB Then
        WholeCompare = -1&
    ElseIf NegativeB And Not NegativeA Then
        WholeCompare = 1&
    Else
        WholeCompare = UnsignedCompare(A, B)
    End If
End Function

' Compares the 64 bits of A and B as unsigned numbers.
Private Function UnsignedCompare(A As Whole, B As Whole) As Long
    UnsignedCompare = 0&
    If A.P3 <> B.P3 Then
        If A.P3 < B.P3 Then UnsignedCompare = -1& Else UnsignedCompare = 1&
    ElseIf A.P2 <> B.P2 Then
        If A.P2 < B.P2 Then UnsignedCompare = -1& Else UnsignedCompare = 1&
    ElseIf A.P1 <> B.P1 Then
        If A.P1 < B.P1 Then UnsignedCompare = -1& Else UnsignedCompare = 1&
    ElseIf A.P0 <> B.P0 Then
        If A.P0 < B.P0 Then UnsignedCompare = -1& Else UnsignedCompare = 1&
    End If
End Function

' R = A + B. False when the result does not fit 64 bits (R is then the
' wrapped value).
Public Function WholeAdd(A As Whole, B As Whole, R As Whole) As Boolean
    Dim Sum As Whole
    Dim Piece As Long
    Piece = A.P0 + B.P0
    Sum.P0 = Piece And PieceMask
    Piece = A.P1 + B.P1 + Piece \ PieceBase
    Sum.P1 = Piece And PieceMask
    Piece = A.P2 + B.P2 + Piece \ PieceBase
    Sum.P2 = Piece And PieceMask
    Piece = A.P3 + B.P3 + Piece \ PieceBase
    Sum.P3 = Piece And PieceMask
    WholeAdd = Not (WholeIsNegative(A) = WholeIsNegative(B) And WholeIsNegative(Sum) <> WholeIsNegative(A))
    R = Sum
End Function

' R = -A. False for the smallest value, whose negation does not fit.
Public Function WholeNegate(A As Whole, R As Whole) As Boolean
    Dim Inverted As Whole
    Dim One As Whole
    Dim Result As Whole
    Inverted.P0 = A.P0 Xor PieceMask
    Inverted.P1 = A.P1 Xor PieceMask
    Inverted.P2 = A.P2 Xor PieceMask
    Inverted.P3 = A.P3 Xor PieceMask
    WholeFromLong 1&, One
    WholeAdd Inverted, One, Result
    WholeNegate = Not (WholeIsNegative(A) And WholeIsNegative(Result))
    R = Result
End Function

' R = A - B. False when the result does not fit 64 bits.
Public Function WholeSubtract(A As Whole, B As Whole, R As Whole) As Boolean
    Dim Difference As Whole
    Dim Piece As Long
    Dim Borrow As Long
    Piece = A.P0 - B.P0
    If Piece < 0& Then Piece = Piece + PieceBase: Borrow = 1& Else Borrow = 0&
    Difference.P0 = Piece
    Piece = A.P1 - B.P1 - Borrow
    If Piece < 0& Then Piece = Piece + PieceBase: Borrow = 1& Else Borrow = 0&
    Difference.P1 = Piece
    Piece = A.P2 - B.P2 - Borrow
    If Piece < 0& Then Piece = Piece + PieceBase: Borrow = 1& Else Borrow = 0&
    Difference.P2 = Piece
    Piece = A.P3 - B.P3 - Borrow
    If Piece < 0& Then Piece = Piece + PieceBase
    Difference.P3 = Piece
    WholeSubtract = Not (WholeIsNegative(A) <> WholeIsNegative(B) And WholeIsNegative(Difference) <> WholeIsNegative(A))
    R = Difference
End Function

' R = A * B. False when the result does not fit 64 bits.
Public Function WholeMultiply(A As Whole, B As Whole, R As Whole) As Boolean
    Dim MagnitudeA As Whole
    Dim MagnitudeB As Whole
    Dim BytesA(0& To 7&) As Long
    Dim BytesB(0& To 7&) As Long
    Dim Product(0& To 15&) As Long
    Dim I As Long
    Dim J As Long
    Dim Carry As Long
    Dim Negative As Boolean
    Dim Result As Whole
    Dim Fits As Boolean

    Negative = WholeIsNegative(A) <> WholeIsNegative(B)
    UnsignedMagnitude A, MagnitudeA
    UnsignedMagnitude B, MagnitudeB
    SplitBytes MagnitudeA, BytesA
    SplitBytes MagnitudeB, BytesB
    ' Products of bytes are below 65536; a column holds at most 8 of them plus
    ' a carry, far inside the Long range.
    For I = 0& To 7&
        For J = 0& To 7&
            Product(I + J) = Product(I + J) + BytesA(I) * BytesB(J)
        Next
    Next
    Carry = 0&
    For I = 0& To 15&
        Product(I) = Product(I) + Carry
        Carry = Product(I) \ 256&
        Product(I) = Product(I) And 255&
    Next

    Fits = True
    For I = 8& To 15&
        If Product(I) <> 0& Then Fits = False
    Next
    Result.P0 = Product(0&) + Product(1&) * 256&
    Result.P1 = Product(2&) + Product(3&) * 256&
    Result.P2 = Product(4&) + Product(5&) * 256&
    Result.P3 = Product(6&) + Product(7&) * 256&
    ' The unsigned magnitude must be at most 2^63 - 1, or exactly 2^63 when
    ' the result is negative.
    If Fits And WholeIsNegative(Result) Then
        If Not Negative Then
            Fits = False
        ElseIf Result.P3 <> SignBit Or Result.P2 <> 0& Or Result.P1 <> 0& Or Result.P0 <> 0& Then
            Fits = False
        End If
    End If
    If Negative And Fits Then WholeNegate Result, Result
    WholeMultiply = Fits
    R = Result
End Function

' The magnitude of A as an unsigned 64-bit value (2^63 for the smallest value).
Private Sub UnsignedMagnitude(A As Whole, R As Whole)
    If WholeIsNegative(A) Then
        WholeNegate A, R
    Else
        R = A
    End If
End Sub

Private Sub SplitBytes(A As Whole, Bytes() As Long)
    Bytes(0&) = A.P0 And 255&
    Bytes(1&) = A.P0 \ 256&
    Bytes(2&) = A.P1 And 255&
    Bytes(3&) = A.P1 \ 256&
    Bytes(4&) = A.P2 And 255&
    Bytes(5&) = A.P2 \ 256&
    Bytes(6&) = A.P3 And 255&
    Bytes(7&) = A.P3 \ 256&
End Sub

' R = A * Factor + Digit on the unsigned 64 bits of A, for reading digits.
' False when the result needs more than 64 bits. Factor is at most 16.
Private Function UnsignedMultiplyAdd(A As Whole, ByVal Factor As Long, ByVal Digit As Long, R As Whole) As Boolean
    Dim Piece As Long
    Dim Result As Whole
    Piece = A.P0 * Factor + Digit
    Result.P0 = Piece And PieceMask
    Piece = A.P1 * Factor + Piece \ PieceBase
    Result.P1 = Piece And PieceMask
    Piece = A.P2 * Factor + Piece \ PieceBase
    Result.P2 = Piece And PieceMask
    Piece = A.P3 * Factor + Piece \ PieceBase
    Result.P3 = Piece And PieceMask
    UnsignedMultiplyAdd = (Piece \ PieceBase) = 0&
    R = Result
End Function

' Reads the digits Text in base Radix (8, 10 or 16) as unsigned 64 bits.
' False when Text is empty, holds a character that is no digit of the base,
' or needs more than 64 bits. A decimal value must also fit a LongLong; hex
' and octal values are bit patterns (&HFFFFFFFFFFFFFFFF is -1), as VB6 reads
' &HFFFF as an Integer -1.
Public Function WholeFromDigits(Text As String, ByVal Radix As Long, R As Whole) As Boolean
    Dim Index As Long
    Dim Digit As Long
    Dim Code As Long
    Dim Result As Whole
    WholeFromDigits = False
    If Len(Text) = 0& Then Exit Function
    For Index = 1& To Len(Text)
        Code = AscW(Mid$(Text, Index, 1&))
        If Code >= 48& And Code <= 57& Then
            Digit = Code - 48&
        ElseIf Code >= 65& And Code <= 70& Then
            Digit = Code - 55&
        ElseIf Code >= 97& And Code <= 102& Then
            Digit = Code - 87&
        Else
            Exit Function
        End If
        If Digit >= Radix Then Exit Function
        If Not UnsignedMultiplyAdd(Result, Radix, Digit, Result) Then Exit Function
    Next
    If Radix = 10& And WholeIsNegative(Result) Then Exit Function
    R = Result
    WholeFromDigits = True
End Function

' The value as decimal text, with a minus sign when negative.
Public Function WholeToText(A As Whole) As String
    Dim Magnitude As Whole
    Dim Pieces(0& To 3&) As Long
    Dim Remainder As Long
    Dim Index As Long
    Dim Text As String
    Dim AllZero As Boolean
    UnsignedMagnitude A, Magnitude
    Pieces(0&) = Magnitude.P0
    Pieces(1&) = Magnitude.P1
    Pieces(2&) = Magnitude.P2
    Pieces(3&) = Magnitude.P3
    Text = ""
    Do
        ' Divide the unsigned value by 10, highest piece first. A partial
        ' value is at most 9 * 65536 + 65535, inside the Long range.
        Remainder = 0&
        For Index = 3& To 0& Step -1&
            Remainder = Remainder * PieceBase + Pieces(Index)
            Pieces(Index) = Remainder \ 10&
            Remainder = Remainder Mod 10&
        Next
        Text = ChrW$(48& + Remainder) & Text
        AllZero = (Pieces(0&) = 0&) And (Pieces(1&) = 0&) And (Pieces(2&) = 0&) And (Pieces(3&) = 0&)
    Loop Until AllZero
    If WholeIsNegative(A) Then Text = "-" & Text
    WholeToText = Text
End Function

' Gives the value as a Long in V when it fits a Long.
Public Function WholeToLong(A As Whole, V As Long) As Boolean
    Dim Negative As Boolean
    Negative = (A.P1 And SignBit) <> 0&
    WholeToLong = False
    If Negative Then
        If A.P2 <> PieceMask Or A.P3 <> PieceMask Then Exit Function
        V = (A.P1 And &H7FFF&) * PieceBase + A.P0
        V = V Or &H80000000&
    Else
        If A.P2 <> 0& Or A.P3 <> 0& Then Exit Function
        V = A.P1 * PieceBase + A.P0
    End If
    WholeToLong = True
End Function

' True when the value lies in Low to High.
Public Function WholeInLongRange(A As Whole, ByVal Low As Long, ByVal High As Long) As Boolean
    Dim V As Long
    WholeInLongRange = False
    If Not WholeToLong(A, V) Then Exit Function
    WholeInLongRange = (V >= Low) And (V <= High)
End Function
