Attribute VB_Name = "BinaryFloat"
' Exact invariant decimal conversion using integer IEEE encodings only.

' TryDecimalDigits expands Mantissa * 2 ^ Exponent for exponents in this range.
' It covers every Double and the midpoint between any two neighbouring Doubles.
Private Const SmallestDyadicExponent As Long = -1075
Private Const LargestDyadicExponent As Long = 1024

Private Const DecimalRadix As Long = 10

Public Function TryParse(ByRef Bytes() As Byte, ByVal Start As Long, ByVal Count As Long, ByVal BitWidth As Long, ByRef Bits As LongLong) As Boolean
    TryParse = InvariantNumbers.TryParseFloating(Bytes, Start, Count, BitWidth, Bits)
End Function

' Decodes a nonnegative finite IEEE encoding as Mantissa * 2 ^ Exponent.
Private Sub Decode(ByVal Bits As LongLong, ByVal BitWidth As Long, ByRef Mantissa As LongLong, ByRef Exponent As Long)
    Dim Unit As LongLong
    Unit = FloatFormats.DoubleLeadingBit
    Dim Bias As Long
    Bias = FloatFormats.DoubleExponentBias + FloatFormats.DoubleFractionBits
    Dim Field As Long
    If BitWidth = FloatFormats.SingleBitWidth Then Unit = FloatFormats.SingleLeadingBit: Bias = FloatFormats.SingleExponentBias + FloatFormats.SingleFractionBits
    Field = Bits \ Unit
    Mantissa = Bits Mod Unit
    If Field = 0 Then
        Exponent = 1 - Bias
    Else
        Mantissa = Mantissa + Unit
        Exponent = Field - Bias
    End If
End Sub

' Expands an IEEE finite value/midpoint into reverse decimal digits and scale.
' Caller owns at least 1100 scratch bytes; this bound covers every binary64 dyadic.
Public Function TryDecimalDigits(ByVal Mantissa As LongLong, ByVal Exponent As Long, ByRef Digits() As Byte, ByRef Used As Long, ByRef Scale As Long) As Boolean
    Dim CandidateUsed As Long
    Dim CandidateScale As Long
    Dim Factor As Long
    Factor = 2
    Dim Count As Long
    Count = Exponent
    Dim Index As Long
    Dim Carry As Long
    Dim Product As Long
    If Mantissa < 0 Or Exponent < SmallestDyadicExponent Or Exponent > LargestDyadicExponent Then TryDecimalDigits = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If BufferPrimitives.ByteStorageLength(Digits) < FloatFormats.DecimalExpansionBytes Then TryDecimalDigits = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Mantissa = 0 Then Digits(0) = 0: CandidateUsed = 1
    Do While Mantissa <> 0
        Digits(CandidateUsed) = Mantissa Mod DecimalRadix
        Mantissa = Mantissa \ DecimalRadix
        CandidateUsed = CandidateUsed + 1
    Loop
    If Exponent < 0 Then Factor = 5: Count = -Exponent: CandidateScale = Exponent
    Do While Count > 0
        Index = 0
        Carry = 0
        Do While Index < CandidateUsed
            Product = Digits(Index) * Factor + Carry
            Digits(Index) = Product Mod DecimalRadix
            Carry = Product \ DecimalRadix
            Index = Index + 1
        Loop
        If Carry <> 0 Then Digits(CandidateUsed) = Carry: CandidateUsed = CandidateUsed + 1
        Count = Count - 1
    Loop
    Used = CandidateUsed
    Scale = CandidateScale
    TryDecimalDigits = True
End Function

' Compares arbitrary-length decimal input with an exact dyadic expansion.
Private Function CompareDyadic(ByRef Bytes() As Byte, ByVal First As Long, ByVal Last As Long, ByVal LeadingZeros As Long, ByVal Places As LongLong, ByVal Mantissa As LongLong, ByVal Exponent As Long, ByRef Digits() As Byte) As Long
    Dim Used As Long
    Dim Scale As Long
    Dim Index As Long
    Dim Position As Long
    Position = First
    Dim Skipped As Long
    Dim InputDigit As Long
    Dim Expected As Long
    If Mantissa = 0 Then CompareDyadic = 1: Exit Function
    If Not TryDecimalDigits(Mantissa, Exponent, Digits, Used, Scale) Then Err.Raise Err.Number
    If Places < Used + Scale Then CompareDyadic = -1: Exit Function
    If Places > Used + Scale Then CompareDyadic = 1: Exit Function
    Index = Used - 1
    Do While Position < Last
        If Bytes(Position) <> CharacterCodes.Period Then
            If Skipped < LeadingZeros Then
                Skipped = Skipped + 1
            Else
                InputDigit = Bytes(Position) - CharacterCodes.Digit0
                Expected = 0
                If Index >= 0 Then Expected = Digits(Index)
                If InputDigit < Expected Then CompareDyadic = -1: Exit Function
                If InputDigit > Expected Then CompareDyadic = 1: Exit Function
                Index = Index - 1
            End If
        End If
        Position = Position + 1
    Loop
    Do While Index >= 0
        If Digits(Index) <> 0 Then CompareDyadic = -1: Exit Function
        Index = Index - 1
    Loop
End Function

' Called only after complete syntax validation by InvariantNumbers.
Public Function TryParseDecimal(ByRef Bytes() As Byte, ByVal First As Long, ByVal Last As Long, ByVal LeadingZeros As Long, ByVal IntegerDigits As Long, ByVal DecimalExponent As LongLong, ByVal Negative As Boolean, ByVal Nonzero As Boolean, ByVal BitWidth As Long, ByRef Bits As LongLong) As Boolean
    Dim Low As LongLong
    Dim High As LongLong
    High = FloatFormats.DoubleLargestFinite
    Dim Middle As LongLong
    Dim Mantissa As LongLong
    Dim Exponent As Long
    Dim Order As Long
    Dim Places As LongLong
    Places = IntegerDigits
    Dim Result As LongLong
    Dim Digits() As Byte
    On Error GoTo Failed
    If BitWidth <> FloatFormats.SingleBitWidth And BitWidth <> FloatFormats.DoubleBitWidth Then TryParseDecimal = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If BitWidth = FloatFormats.SingleBitWidth Then High = FloatFormats.SingleLargestFinite
    Places = Places - LeadingZeros + DecimalExponent
    If Nonzero Then
        If Not BufferPrimitives.TryResizeBytes(Digits, FloatFormats.DecimalExpansionBytes, False) Then Exit Function
        ' Conversions check the mathematical range before nearest/even rounding.
        Call Decode(High, BitWidth, Mantissa, Exponent)
        If CompareDyadic(Bytes, First, Last, LeadingZeros, Places, Mantissa, Exponent, Digits) > 0 Then TryParseDecimal = FilePrimitives.SetError(ErrorNumbers.Overflow): Exit Function
        Do While Low < High
            Middle = Low + (High - Low) \ 2 + 1
            Call Decode(Middle, BitWidth, Mantissa, Exponent)
            Order = CompareDyadic(Bytes, First, Last, LeadingZeros, Places, Mantissa, Exponent, Digits)
            If Order < 0 Then
                High = Middle - 1
            Else
                Low = Middle
            End If
        Loop
        Result = Low
        Call Decode(Low, BitWidth, Mantissa, Exponent)
        ' The upper neighbour is one unit in this binade, also at a binade edge.
        Mantissa = Mantissa * 2 + 1
        Exponent = Exponent - 1
        Order = CompareDyadic(Bytes, First, Last, LeadingZeros, Places, Mantissa, Exponent, Digits)
        If Order > 0 Or (Order = 0 And Low Mod 2 <> 0) Then Result = Result + 1
        If BitWidth = FloatFormats.SingleBitWidth Then
            If Result = FloatFormats.SingleInfinity Then TryParseDecimal = FilePrimitives.SetError(ErrorNumbers.Overflow): Exit Function
        Else
            If Result = FloatFormats.DoubleInfinity Then TryParseDecimal = FilePrimitives.SetError(ErrorNumbers.Overflow): Exit Function
        End If
    End If
    If Negative Then
        If BitWidth = FloatFormats.SingleBitWidth Then
            Result = Result + FloatFormats.SingleSignBit
        Else
            Result = FloatFormats.DoubleSignBit + Result
        End If
    End If
    Bits = Result
    TryParseDecimal = True
    Exit Function
Failed:
    TryParseDecimal = False
End Function
