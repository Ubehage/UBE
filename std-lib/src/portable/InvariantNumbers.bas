Attribute VB_Name = "InvariantNumbers"
' Parses complete invariant numeric text without floating point or host locale state.

' Number bases accepted in invariant numeric text.
Private Const DecimalRadix As Long = 10
Private Const HexadecimalRadix As Long = 16
Private Const OctalRadix As Long = 8

' A decimal exponent is clamped this far beyond the text length. The margin covers the full
' binary64 subnormal range as well as integer conversion.
Private Const ExponentMargin As Long = 1200

' The smallest LongLong. Magnitudes are accumulated as negative numbers so this value is reachable.
Private Const LongLongMinimum As LongLong = -9223372036854775808&&

' A LongLong holds at most this many decimal digits.
Private Const LongLongDecimalDigits As Long = 19

' The digit at which decimal rounding is a tie.
Private Const RoundingTie As Long = 5

' Unicode White_Space scalars outside ASCII.
Private Const NextLine As Long = 133
Private Const NoBreakSpace As Long = 160
Private Const OghamSpaceMark As Long = 5760
Private Const EnQuad As Long = 8192
Private Const HairSpace As Long = 8202
Private Const LineSeparator As Long = 8232
Private Const ParagraphSeparator As Long = 8233
Private Const NarrowNoBreakSpace As Long = 8239
Private Const MediumMathematicalSpace As Long = 8287
Private Const IdeographicSpace As Long = 12288

Private Type NumberText
    First As Long
    Last As Long
    Radix As Long
    Negative As Boolean
    Nonzero As Boolean
    LeadingZeros As Long
    IntegerDigits As Long
    Exponent As LongLong
End Type

' Records a recoverable conversion error without raising a language FAIL.
Private Intrinsic Function RecordError(ByVal Number As Long) As Boolean
Attribute RecordError.UBE_Primitive = "Error.Set"
End Function

' Uses the Unicode White_Space property, independent of the target locale.
Private Function WhiteSpace(ByVal Scalar As Long) As Boolean
    If Scalar >= CharacterCodes.HorizontalTab And Scalar <= CharacterCodes.CarriageReturn Then WhiteSpace = True: Exit Function
    If Scalar = CharacterCodes.Space Or Scalar = NextLine Or Scalar = NoBreakSpace Or Scalar = OghamSpaceMark Then WhiteSpace = True: Exit Function
    If Scalar >= EnQuad And Scalar <= HairSpace Then WhiteSpace = True: Exit Function
    WhiteSpace = Scalar = LineSeparator Or Scalar = ParagraphSeparator Or Scalar = NarrowNoBreakSpace Or Scalar = MediumMathematicalSpace Or Scalar = IdeographicSpace
End Function

' Validates the counted UTF-8 span and removes only surrounding whitespace.
Private Function TrimSpan(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long, ByRef First As Long, ByRef Last As Long) As Boolean
    Dim Capacity As Long
    Dim Limit As Long
    Dim Position As Long
    Dim Scalar As Long
    Dim ByteWidth As Long
    Dim Seen As Boolean
    Capacity = BufferPrimitives.ByteStorageLength(Bytes)
    If Offset < 0 Or Count < 0 Or Offset > Capacity Then TrimSpan = RecordError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Count > Capacity - Offset Then TrimSpan = RecordError(ErrorNumbers.InvalidProcedureCall): Exit Function
    Limit = Offset + Count
    Position = Offset
    Do While Position < Limit
        If Not Utf8.TryDecodeScalar(Bytes, Position, Limit, Scalar, ByteWidth) Then TrimSpan = RecordError(ErrorNumbers.TypeMismatch): Exit Function
        If Not WhiteSpace(Scalar) Then
            If Not Seen Then First = Position
            Seen = True
            Last = Position + ByteWidth
        End If
        Position = Position + ByteWidth
    Loop
    If Not Seen Then TrimSpan = RecordError(ErrorNumbers.TypeMismatch): Exit Function
    TrimSpan = True
End Function

' Classifies one ASCII digit; other scalars cannot occur in invariant numeric syntax.
Private Function Digit(ByVal Code As Long) As Long
    Digit = -1
    If Code >= CharacterCodes.Digit0 And Code <= CharacterCodes.Digit9 Then Digit = Code - CharacterCodes.Digit0: Exit Function
    If Code >= CharacterCodes.UpperA And Code <= CharacterCodes.UpperF Then Digit = Code - CharacterCodes.UpperA + DecimalRadix: Exit Function
    If Code >= CharacterCodes.LowerA And Code <= CharacterCodes.LowerF Then Digit = Code - CharacterCodes.LowerA + DecimalRadix
End Function

' Validates every character before conversion; exponent saturation cannot hide a bad suffix.
Private Function Describe(ByRef Bytes() As Byte, ByVal First As Long, ByVal Last As Long, ByRef Description As NumberText) As Boolean
    Dim Position As Long
    Position = First
    Dim Code As Long
    Dim Value As Long
    Dim Digits As Long
    Dim PointSeen As Boolean
    Dim ExponentNegative As Boolean
    Dim ExponentLimit As LongLong
    ExponentLimit = Last - First
    ExponentLimit = ExponentLimit + ExponentMargin
    Description.Radix = DecimalRadix
    Code = Bytes(Position)
    If Code = CharacterCodes.PlusSign Or Code = CharacterCodes.MinusSign Then
        Description.Negative = Code = CharacterCodes.MinusSign
        Position = Position + 1
    End If
    If Position = Last Then Describe = RecordError(ErrorNumbers.TypeMismatch): Exit Function
    If Bytes(Position) = CharacterCodes.Ampersand Then
        Position = Position + 1
        If Position = Last Then Describe = RecordError(ErrorNumbers.TypeMismatch): Exit Function
        Code = Bytes(Position)
        If Code = CharacterCodes.UpperH Or Code = CharacterCodes.LowerH Then Description.Radix = HexadecimalRadix
        If Code = CharacterCodes.UpperO Or Code = CharacterCodes.LowerO Then Description.Radix = OctalRadix
        If Description.Radix = DecimalRadix Then Describe = RecordError(ErrorNumbers.TypeMismatch): Exit Function
        Position = Position + 1
    End If
    Description.First = Position
    Do While Position < Last
        Code = Bytes(Position)
        Value = Digit(Code)
        If Description.Radix = DecimalRadix And (Code = CharacterCodes.UpperE Or Code = CharacterCodes.LowerE) Then Exit Do
        If Description.Radix = DecimalRadix And Code = CharacterCodes.Period Then
            If PointSeen Then Describe = RecordError(ErrorNumbers.TypeMismatch): Exit Function
            PointSeen = True
        Else
            If Value < 0 Or Value >= Description.Radix Then Describe = RecordError(ErrorNumbers.TypeMismatch): Exit Function
            Digits = Digits + 1
            If Not PointSeen Then Description.IntegerDigits = Description.IntegerDigits + 1
            If Value <> 0 Then Description.Nonzero = True
            If Not Description.Nonzero Then Description.LeadingZeros = Description.LeadingZeros + 1
        End If
        Position = Position + 1
    Loop
    Description.Last = Position
    If Digits = 0 Then Describe = RecordError(ErrorNumbers.TypeMismatch): Exit Function
    If Position < Last Then
        Position = Position + 1
        If Position = Last Then Describe = RecordError(ErrorNumbers.TypeMismatch): Exit Function
        Code = Bytes(Position)
        If Code = CharacterCodes.PlusSign Or Code = CharacterCodes.MinusSign Then
            ExponentNegative = Code = CharacterCodes.MinusSign
            Position = Position + 1
        End If
        If Position = Last Then Describe = RecordError(ErrorNumbers.TypeMismatch): Exit Function
        Do While Position < Last
            Value = Bytes(Position) - CharacterCodes.Digit0
            If Value < 0 Or Value >= DecimalRadix Then Describe = RecordError(ErrorNumbers.TypeMismatch): Exit Function
            If Description.Exponent < ExponentLimit Then
                Description.Exponent = (Description.Exponent * DecimalRadix) + Value
                If Description.Exponent > ExponentLimit Then Description.Exponent = ExponentLimit
            End If
            Position = Position + 1
        Loop
        If ExponentNegative Then Description.Exponent = -Description.Exponent
    End If
    Describe = True
End Function

' Parses IEEE bit encodings through the same complete invariant scanner.
Public Function TryParseFloating(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long, ByVal BitWidth As Long, ByRef Value As LongLong) As Boolean
    Dim First As Long
    Dim Last As Long
    Dim Description As NumberText
    On Error GoTo Failed
    If BitWidth <> 32 And BitWidth <> 64 Then TryParseFloating = RecordError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Not TrimSpan(Bytes, Offset, Count, First, Last) Then Exit Function
    If Not Describe(Bytes, First, Last, Description) Then Exit Function
    If Description.Radix <> DecimalRadix Then TryParseFloating = RecordError(ErrorNumbers.TypeMismatch): Exit Function
    TryParseFloating = BinaryFloat.TryParseDecimal(Bytes, Description.First, Description.Last, Description.LeadingZeros, Description.IntegerDigits, Description.Exponent, Description.Negative, Description.Nonzero, BitWidth, Value)
    Exit Function
Failed:
    TryParseFloating = False
End Function

' Accumulates a magnitude negatively so the full signed LongLong range is representable.
Private Function AppendDigit(ByRef Accumulator As LongLong, ByVal Value As Long, ByVal Radix As Long) As Boolean
    Dim Threshold As LongLong
    Threshold = LongLongMinimum
    Threshold = (Threshold + Value) \ Radix
    If Accumulator < Threshold Then AppendDigit = RecordError(ErrorNumbers.Overflow): Exit Function
    Accumulator = (Accumulator * Radix) - Value
    AppendDigit = True
End Function

' Converts an already validated decimal to its exact nearest integer, ties to even.
Private Function RoundedDecimal(ByRef Bytes() As Byte, ByRef Description As NumberText, ByRef Result As LongLong) As Boolean
    Dim IntegerPlaces As LongLong
    IntegerPlaces = Description.IntegerDigits
    Dim Position As Long
    Position = Description.First
    Dim Ordinal As Long
    Dim Value As Long
    Dim RoundDigit As Long
    Dim Sticky As Boolean
    Dim Magnitude As LongLong
    IntegerPlaces = IntegerPlaces - Description.LeadingZeros + Description.Exponent
    If Not Description.Nonzero Or IntegerPlaces < 0 Then Result = 0: RoundedDecimal = True: Exit Function
    If IntegerPlaces > LongLongDecimalDigits Then RoundedDecimal = RecordError(ErrorNumbers.Overflow): Exit Function
    Do While Position < Description.Last
        If Bytes(Position) <> CharacterCodes.Period Then
            Value = Bytes(Position) - CharacterCodes.Digit0
            Ordinal = Ordinal + 1
            If Ordinal > Description.LeadingZeros Then
                If Ordinal - Description.LeadingZeros <= IntegerPlaces Then
                    If Not AppendDigit(Magnitude, Value, DecimalRadix) Then Exit Function
                ElseIf Ordinal - Description.LeadingZeros = IntegerPlaces + 1 Then
                    RoundDigit = Value
                ElseIf Value <> 0 Then
                    Sticky = True
                End If
            End If
        End If
        Position = Position + 1
    Loop
    Ordinal = Ordinal - Description.LeadingZeros
    Do While Ordinal < IntegerPlaces
        If Not AppendDigit(Magnitude, 0, DecimalRadix) Then Exit Function
        Ordinal = Ordinal + 1
    Loop
    If RoundDigit > RoundingTie Or (RoundDigit = RoundingTie And (Sticky Or Magnitude Mod 2 <> 0)) Then
        If Magnitude = LongLongMinimum Then RoundedDecimal = RecordError(ErrorNumbers.Overflow): Exit Function
        Magnitude = Magnitude - 1
    End If
    Result = Magnitude
    RoundedDecimal = True
End Function

' Parses one complete numeric value and publishes only after rounding and destination range checks.
Public Function TryParseInteger(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long, ByVal Minimum As LongLong, ByVal Maximum As LongLong, ByRef Value As LongLong) As Boolean
    Dim First As Long
    Dim Last As Long
    Dim Description As NumberText
    Dim Result As LongLong
    Dim Position As Long
    On Error GoTo Failed
    If Minimum > Maximum Then TryParseInteger = RecordError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Not TrimSpan(Bytes, Offset, Count, First, Last) Then Exit Function
    If Not Describe(Bytes, First, Last, Description) Then Exit Function
    If Description.Radix = DecimalRadix Then
        If Not RoundedDecimal(Bytes, Description, Result) Then Exit Function
    Else
        Position = Description.First
        Do While Position < Description.Last
            If Not AppendDigit(Result, Digit(Bytes(Position)), Description.Radix) Then Exit Function
            Position = Position + 1
        Loop
    End If
    If Not Description.Negative Then
        If Result = LongLongMinimum Then TryParseInteger = RecordError(ErrorNumbers.Overflow): Exit Function
        Result = -Result
    End If
    If Result < Minimum Or Result > Maximum Then TryParseInteger = RecordError(ErrorNumbers.Overflow): Exit Function
    Value = Result
    TryParseInteger = True
    Exit Function
Failed:
    TryParseInteger = False
End Function

' Folds ASCII only: the accepted Boolean words have no locale-sensitive letters.
Private Function LowerAscii(ByVal Code As Long) As Long
    LowerAscii = Code
    If Code >= CharacterCodes.UpperA And Code <= CharacterCodes.UpperZ Then LowerAscii = Code + CharacterCodes.LowerCaseOffset
End Function

' Numeric Boolean conversion tests exact mathematical zero, without integer rounding or overflow.
Public Function TryParseBoolean(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long, ByRef Value As Boolean) As Boolean
    Dim First As Long
    Dim Last As Long
    Dim Description As NumberText
    On Error GoTo Failed
    If Not TrimSpan(Bytes, Offset, Count, First, Last) Then Exit Function
    If Last - First = 4 Then
        If LowerAscii(Bytes(First)) = CharacterCodes.LowerT And LowerAscii(Bytes(First + 1)) = CharacterCodes.LowerR And LowerAscii(Bytes(First + 2)) = CharacterCodes.LowerU And LowerAscii(Bytes(First + 3)) = CharacterCodes.LowerE Then
            Value = True: TryParseBoolean = True: Exit Function
        End If
    End If
    If Last - First = 5 Then
        If LowerAscii(Bytes(First)) = CharacterCodes.LowerF And LowerAscii(Bytes(First + 1)) = CharacterCodes.LowerA And LowerAscii(Bytes(First + 2)) = CharacterCodes.LowerL And LowerAscii(Bytes(First + 3)) = CharacterCodes.LowerS And LowerAscii(Bytes(First + 4)) = CharacterCodes.LowerE Then
            Value = False: TryParseBoolean = True: Exit Function
        End If
    End If
    If Not Describe(Bytes, First, Last, Description) Then Exit Function
    Value = Description.Nonzero
    TryParseBoolean = True
    Exit Function
Failed:
    TryParseBoolean = False
End Function
