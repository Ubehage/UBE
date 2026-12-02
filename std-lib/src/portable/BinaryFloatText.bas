Attribute VB_Name = "BinaryFloatText"
' Shortest invariant decimal coefficients, checked against exact IEEE intervals.

' The most significant decimal digits ever needed to write a value so that it reads back unchanged.
Private Const SingleRoundTripDigits As Long = 9
Private Const DoubleRoundTripDigits As Long = 17

Private Const DecimalRadix As Long = 10

' The most digits Visual Basic writes for a Single and for a Double.
Private Const SingleShownDigits As Long = 7
Private Const DoubleShownDigits As Long = 15

' A dropped digit above this rounds up; exactly this is a tie.
Private Const RoundingTie As Long = 5

' Compares Coefficient * 10^DecimalExponent with an exact decimal expansion.
Private Function CompareDecimal(ByVal Coefficient As LongLong, ByVal DecimalExponent As Long, ByRef Digits() As Byte, ByVal DigitCount As Long, ByVal Scale As Long) As Long
    Dim Candidate(0 To 19) As Byte
    Dim Count As Long
    Dim Index As Long
    Dim Other As Long
    Dim Expected As Long
    Do While Coefficient <> 0
        Candidate(Count) = Coefficient Mod DecimalRadix
        Coefficient = Coefficient \ DecimalRadix
        Count = Count + 1
    Loop
    If Count + DecimalExponent < DigitCount + Scale Then CompareDecimal = -1: Exit Function
    If Count + DecimalExponent > DigitCount + Scale Then CompareDecimal = 1: Exit Function
    Index = Count - 1
    Other = DigitCount - 1
    Do While Index >= 0 Or Other >= 0
        Expected = 0
        If Other >= 0 Then Expected = Digits(Other)
        Coefficient = 0
        If Index >= 0 Then Coefficient = Candidate(Index)
        If Coefficient < Expected Then CompareDecimal = -1: Exit Function
        If Coefficient > Expected Then CompareDecimal = 1: Exit Function
        Index = Index - 1
        Other = Other - 1
    Loop
End Function

Private Sub Render(ByRef Bytes() As Byte, ByRef Used As Long, ByVal Negative As Boolean, ByVal Coefficient As LongLong, ByVal DecimalExponent As Long)
    Dim Digits(0 To 19) As Byte
    Dim Count As Long
    Dim Index As Long
    Dim ScientificExponent As Long
    Dim ScientificLength As Long
    Dim FixedLength As Long
    Dim Position As Long
    Dim AbsoluteExponent As Long
    On Error GoTo Failed
    Do While Coefficient Mod DecimalRadix = 0 And Coefficient <> 0
        Coefficient = Coefficient \ DecimalRadix
        DecimalExponent = DecimalExponent + 1
    Loop
    If Not ByteText.TryAppendInteger(Digits, Count, Coefficient) Then Err.Raise Err.Number
    ScientificExponent = DecimalExponent + Count - 1
    ScientificLength = Count
    If Count > 1 Then ScientificLength = ScientificLength + 1
    If ScientificExponent <> 0 Then
        ScientificLength = ScientificLength + 2
        AbsoluteExponent = ScientificExponent
        If AbsoluteExponent < 0 Then ScientificLength = ScientificLength + 1: AbsoluteExponent = -AbsoluteExponent
        Do While AbsoluteExponent >= DecimalRadix
            ScientificLength = ScientificLength + 1
            AbsoluteExponent = AbsoluteExponent \ DecimalRadix
        Loop
    End If
    Position = Count + DecimalExponent
    FixedLength = Count
    If DecimalExponent >= 0 Then FixedLength = Position
    If DecimalExponent < 0 Then
        FixedLength = Count + 1
        If Position <= 0 Then FixedLength = 2 - DecimalExponent
    End If
    Used = 0
    If Negative Then Bytes(Used) = CharacterCodes.MinusSign: Used = Used + 1
    If FixedLength <= ScientificLength Then
        If Position <= 0 Then
            Bytes(Used) = CharacterCodes.Digit0: Used = Used + 1
            Bytes(Used) = CharacterCodes.Period: Used = Used + 1
            Do While Position < 0
                Bytes(Used) = CharacterCodes.Digit0: Used = Used + 1
                Position = Position + 1
            Loop
        End If
        Do While Index < Count
            If Index = Position And Position > 0 Then Bytes(Used) = CharacterCodes.Period: Used = Used + 1
            Bytes(Used) = Digits(Index): Used = Used + 1
            Index = Index + 1
        Loop
        Do While Index < Position
            Bytes(Used) = CharacterCodes.Digit0: Used = Used + 1
            Index = Index + 1
        Loop
    Else
        Bytes(Used) = Digits(0): Used = Used + 1
        Index = 1
        If Count > 1 Then Bytes(Used) = CharacterCodes.Period: Used = Used + 1
        Do While Index < Count
            Bytes(Used) = Digits(Index): Used = Used + 1
            Index = Index + 1
        Loop
        If ScientificExponent <> 0 Then
            Bytes(Used) = CharacterCodes.UpperE: Used = Used + 1
            If Not ByteText.TryAppendInteger(Bytes, Used, ScientificExponent) Then Err.Raise Err.Number
        End If
    End If
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

Public Function TryAppend(ByRef Destination() As Byte, ByRef Used As Long, ByVal Bits As LongLong, ByVal BitWidth As Long) As Boolean
    Dim Negative As Boolean
    Dim Mantissa As LongLong
    Dim Exponent As Long
    Dim Kind As Long
    Dim Digits() As Byte
    Dim LowerDigits() As Byte
    Dim UpperDigits() As Byte
    Dim Scratch(0 To 47) As Byte
    Dim DigitCount As Long
    Dim Scale As Long
    Dim Count As Long
    Dim Precision As Long
    Dim Limit As Long
    Limit = DoubleRoundTripDigits
    Dim Index As Long
    Dim Coefficient As LongLong
    Dim Rounded As LongLong
    Dim Candidate As LongLong
    Dim DecimalExponent As Long
    Dim RoundUp As Boolean
    Dim Tail As Boolean
    Dim Attempt As Long
    Dim Accepted As Boolean
    Dim Capacity As Long
    Dim LowerCount As Long
    Dim UpperCount As Long
    Dim LowerScale As Long
    Dim UpperScale As Long
    Dim Unit As LongLong
    Unit = FloatFormats.DoubleLeadingBit
    Dim MinimumExponent As Long
    MinimumExponent = FloatFormats.DoubleMinimumExponent
    Dim MaximumExponent As Long
    MaximumExponent = FloatFormats.DoubleMaximumExponent
    Dim LowerMantissa As LongLong
    Dim LowerExponent As Long
    Dim LowerClosed As Boolean
    Dim UpperClosed As Boolean
    Dim Order As Long
    Dim Endpoint As Byte
    On Error GoTo Failed
    Capacity = BufferPrimitives.ByteStorageLength(Destination)
    If Used < 0 Then TryAppend = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Used > Capacity Then TryAppend = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Capacity > 0 Then Endpoint = Destination(0): Endpoint = Destination(Capacity - 1)
    If Not BinaryFloatValues.TryDecode(Bits, BitWidth, Negative, Mantissa, Exponent, Kind) Then Exit Function
    If Kind <> FloatFormats.FiniteKind Then TryAppend = FilePrimitives.SetError(ErrorNumbers.Overflow): Exit Function
    If Mantissa = 0 Then
        If Negative Then Scratch(0) = CharacterCodes.MinusSign: Count = 1
        Scratch(Count) = CharacterCodes.Digit0: Count = Count + 1
    Else
        If Not BufferPrimitives.TryResizeBytes(Digits, FloatFormats.DecimalExpansionBytes, False) Then Exit Function
        If Not BinaryFloat.TryDecimalDigits(Mantissa, Exponent, Digits, DigitCount, Scale) Then Exit Function
        If Not BufferPrimitives.TryResizeBytes(LowerDigits, FloatFormats.DecimalExpansionBytes, False) Then Exit Function
        If Not BufferPrimitives.TryResizeBytes(UpperDigits, FloatFormats.DecimalExpansionBytes, False) Then Exit Function
        If BitWidth = FloatFormats.SingleBitWidth Then Limit = SingleRoundTripDigits: Unit = FloatFormats.SingleLeadingBit: MinimumExponent = FloatFormats.SingleMinimumExponent: MaximumExponent = FloatFormats.SingleMaximumExponent
        LowerMantissa = Mantissa * 2 - 1
        LowerExponent = Exponent - 1
        If Mantissa = Unit And Exponent > MinimumExponent Then LowerMantissa = Mantissa * 4 - 1: LowerExponent = Exponent - 2
        If Not BinaryFloat.TryDecimalDigits(LowerMantissa, LowerExponent, LowerDigits, LowerCount, LowerScale) Then Exit Function
        LowerClosed = Mantissa Mod 2 = 0
        UpperClosed = LowerClosed
        If Exponent = MaximumExponent And Mantissa = Unit * 2 - 1 Then
            ' Checked text conversion rejects every mathematical value above maxfinite.
            If Not BinaryFloat.TryDecimalDigits(Mantissa, Exponent, UpperDigits, UpperCount, UpperScale) Then Exit Function
            UpperClosed = True
        Else
            If Not BinaryFloat.TryDecimalDigits(Mantissa * 2 + 1, Exponent - 1, UpperDigits, UpperCount, UpperScale) Then Exit Function
        End If
        Precision = 1
        Do While Precision <= Limit And Not Accepted
            Index = DigitCount - Precision
            Coefficient = Coefficient * DecimalRadix
            If Index >= 0 Then Coefficient = Coefficient + Digits(Index)
            DecimalExponent = DigitCount + Scale - Precision
            Rounded = Coefficient
            RoundUp = False
            If Index > 0 Then
                Tail = False
                Attempt = Index - 2
                Do While Attempt >= 0
                    If Digits(Attempt) <> 0 Then Tail = True
                    Attempt = Attempt - 1
                Loop
                If Digits(Index - 1) > RoundingTie Then RoundUp = True
                If Digits(Index - 1) = RoundingTie Then RoundUp = Tail Or Coefficient Mod 2 <> 0
            End If
            If RoundUp Then Rounded = Rounded + 1
            Attempt = 0
            Do While Attempt < 2 And Not Accepted
                Candidate = Rounded
                If Attempt = 1 Then
                    Candidate = Coefficient + 1
                    If RoundUp Then Candidate = Coefficient
                End If
                Order = CompareDecimal(Candidate, DecimalExponent, LowerDigits, LowerCount, LowerScale)
                Accepted = Order > 0 Or (Order = 0 And LowerClosed)
                If Accepted Then
                    Order = CompareDecimal(Candidate, DecimalExponent, UpperDigits, UpperCount, UpperScale)
                    Accepted = Order < 0 Or (Order = 0 And UpperClosed)
                End If
                If Accepted Then Call Render(Scratch, Count, Negative, Candidate, DecimalExponent)
                Attempt = Attempt + 1
            Loop
            Precision = Precision + 1
        Loop
        If Not Accepted Then TryAppend = FilePrimitives.SetError(ErrorNumbers.TypeMismatch): Exit Function
    End If
    If Count > Capacity - Used Then TryAppend = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Not BufferPrimitives.CopyByteRange(Scratch, 0, Destination, Used, Count) Then Exit Function
    Used = Used + Count
    TryAppend = True
    Exit Function
Failed:
    TryAppend = False
End Function

' Appends a finite number as Visual Basic writes it: at most 15 digits for a Double and 7 for a
' Single, rounded with a half going away from zero, and without zeros at the end. The decimal sign
' is always a full stop here; the caller replaces it. A number below 1 gets a zero before the sign
' when LeadingZero is set.
'
' Plain digits are used when the whole part has no more digits than the most that are written, and
' for a number below 1 when the zeros after the sign and the digits together are no more than
' that. Otherwise the form is one digit, the sign, the other digits, E, a plus or minus and at
' least two digits of exponent: 1.5E+20 and 1.2345E-04.
Public Function TryAppendShown(ByRef Destination() As Byte, ByRef Used As Long, ByVal Bits As LongLong, ByVal BitWidth As Long, ByVal LeadingZero As Boolean) As Boolean
    Dim Digits() As Byte
    Dim Top(0 To 15) As Byte
    Dim Scratch(0 To 47) As Byte
    Dim Negative As Boolean
    Dim Mantissa As LongLong
    Dim Exponent As Long
    Dim Kind As Long
    Dim DigitCount As Long
    Dim Scale As Long
    Dim Most As Long
    Dim Whole As Long
    Dim Shown As Long
    Dim Index As Long
    Dim Source As Long
    Dim Count As Long
    Dim Capacity As Long
    Dim Power As Long
    Dim Carry As Boolean
    On Error GoTo Failed
    Capacity = BufferPrimitives.ByteStorageLength(Destination)
    If Used < 0 Then TryAppendShown = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Used > Capacity Then TryAppendShown = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Not BinaryFloatValues.TryDecode(Bits, BitWidth, Negative, Mantissa, Exponent, Kind) Then Exit Function
    If Kind <> FloatFormats.FiniteKind Then TryAppendShown = FilePrimitives.SetError(ErrorNumbers.Overflow): Exit Function
    If Mantissa = 0 Then
        Scratch(0) = CharacterCodes.Digit0
        Count = 1
    Else
        Most = DoubleShownDigits
        If BitWidth = FloatFormats.SingleBitWidth Then Most = SingleShownDigits
        If Not BufferPrimitives.TryResizeBytes(Digits, FloatFormats.DecimalExpansionBytes, False) Then Exit Function
        If Not BinaryFloat.TryDecimalDigits(Mantissa, Exponent, Digits, DigitCount, Scale) Then Exit Function
        ' The digits are held lowest first; Top takes the highest ones, highest first.
        Do While Index < Most
            Source = DigitCount - 1 - Index
            If Source >= 0 Then Top(Index) = Digits(Source)
            Index = Index + 1
        Loop
        Whole = DigitCount + Scale
        Source = DigitCount - 1 - Most
        If Source >= 0 Then Carry = Digits(Source) >= RoundingTie
        Index = Most - 1
        Do While Carry And Index >= 0
            If Top(Index) = 9 Then
                Top(Index) = 0
                Index = Index - 1
            Else
                Top(Index) = Top(Index) + 1
                Carry = False
            End If
        Loop
        If Carry Then
            ' Every digit was a nine: the number is a one with zeros, one place higher.
            Top(0) = 1
            Whole = Whole + 1
        End If
        Shown = Most
        Carry = Shown > 1
        Do While Carry
            Carry = False
            If Top(Shown - 1) = 0 Then
                Shown = Shown - 1
                Carry = Shown > 1
            End If
        Loop
        If Negative Then Scratch(0) = CharacterCodes.MinusSign: Count = 1
        If Whole > 0 And Whole <= Most Then
            Index = 0
            Do While Index < Whole Or Index < Shown
                If Index = Whole Then Scratch(Count) = CharacterCodes.Period: Count = Count + 1
                Scratch(Count) = CharacterCodes.Digit0 + Top(Index)
                Count = Count + 1
                Index = Index + 1
            Loop
        ElseIf Whole <= 0 And Shown - Whole <= Most Then
            If LeadingZero Then Scratch(Count) = CharacterCodes.Digit0: Count = Count + 1
            Scratch(Count) = CharacterCodes.Period
            Count = Count + 1
            Index = Whole
            Do While Index < 0
                Scratch(Count) = CharacterCodes.Digit0
                Count = Count + 1
                Index = Index + 1
            Loop
            Do While Index < Shown
                Scratch(Count) = CharacterCodes.Digit0 + Top(Index)
                Count = Count + 1
                Index = Index + 1
            Loop
        Else
            Index = 0
            Do While Index < Shown
                If Index = 1 Then Scratch(Count) = CharacterCodes.Period: Count = Count + 1
                Scratch(Count) = CharacterCodes.Digit0 + Top(Index)
                Count = Count + 1
                Index = Index + 1
            Loop
            Scratch(Count) = CharacterCodes.UpperE
            Count = Count + 1
            Power = Whole - 1
            Scratch(Count) = CharacterCodes.PlusSign
            If Power < 0 Then Scratch(Count) = CharacterCodes.MinusSign: Power = -Power
            Count = Count + 1
            If Power >= 100 Then Scratch(Count) = CharacterCodes.Digit0 + Power \ 100: Count = Count + 1
            Scratch(Count) = CharacterCodes.Digit0 + (Power \ 10) Mod 10
            Scratch(Count + 1) = CharacterCodes.Digit0 + Power Mod 10
            Count = Count + 2
        End If
    End If
    If Count > Capacity - Used Then TryAppendShown = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Not BufferPrimitives.CopyByteRange(Scratch, 0, Destination, Used, Count) Then Exit Function
    Used = Used + Count
    TryAppendShown = True
    Exit Function
Failed:
    TryAppendShown = False
End Function
