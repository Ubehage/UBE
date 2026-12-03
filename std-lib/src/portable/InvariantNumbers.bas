Attribute VB_Name = "InvariantNumbers"
' Parses complete numeric text without floating point or host locale state: the invariant form the
' language itself uses, and the form Visual Basic reads when a text is given to a number variable,
' for which the caller supplies the signs of the regional settings.

' Number bases accepted in invariant numeric text.
Private Const DecimalRadix As Long = 10
Private Const HexadecimalRadix As Long = 16
Private Const OctalRadix As Long = 8

' A decimal exponent is clamped this far beyond the text length. The margin covers the full
' binary64 subnormal range as well as integer conversion.
Private Const ExponentMargin As Long = 1200

' The smallest LongLong. Magnitudes are accumulated as negative numbers so this value is reachable.
Private Const LongLongMinimum As LongLong = -9223372036854775808&&

' The largest values of Integer, Long and LongLong.
Private Const IntegerLargest As LongLong = 32767
Private Const LongLargest As LongLong = 2147483647
Private Const LongLongLargest As LongLong = 9223372036854775807&&

' How many patterns 16 bits and 32 bits have.
Private Const IntegerPatterns As LongLong = 65536
Private Const HalfPatterns As LongLong = 4294967296&&

' A byte below this is one whole character in UTF-8.
Private Const FirstLeadByte As Long = 128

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
    If SpellsTrue(Bytes, First, Last, False) Then Value = True: TryParseBoolean = True: Exit Function
    If SpellsFalse(Bytes, First, Last, False) Then Value = False: TryParseBoolean = True: Exit Function
    If Not Describe(Bytes, First, Last, Description) Then Exit Function
    Value = Description.Nonzero
    TryParseBoolean = True
    Exit Function
Failed:
    TryParseBoolean = False
End Function

' The lower-case form of a letter of a Boolean word. When only capitals are accepted, a lower-case
' letter gives zero, which matches nothing.
Private Function WordLetter(ByVal Code As Long, ByVal CapitalsOnly As Boolean) As Long
    If CapitalsOnly And Code >= CharacterCodes.LowerA And Code <= CharacterCodes.LowerZ Then Exit Function
    WordLetter = LowerAscii(Code)
End Function

' Tells whether the bytes from First up to Last are the word True.
Private Function SpellsTrue(ByRef Bytes() As Byte, ByVal First As Long, ByVal Last As Long, ByVal CapitalsOnly As Boolean) As Boolean
    If Last - First <> 4 Then Exit Function
    SpellsTrue = WordLetter(Bytes(First), CapitalsOnly) = CharacterCodes.LowerT And WordLetter(Bytes(First + 1), CapitalsOnly) = CharacterCodes.LowerR And WordLetter(Bytes(First + 2), CapitalsOnly) = CharacterCodes.LowerU And WordLetter(Bytes(First + 3), CapitalsOnly) = CharacterCodes.LowerE
End Function

' Tells whether the bytes from First up to Last are the word False.
Private Function SpellsFalse(ByRef Bytes() As Byte, ByVal First As Long, ByVal Last As Long, ByVal CapitalsOnly As Boolean) As Boolean
    If Last - First <> 5 Then Exit Function
    SpellsFalse = WordLetter(Bytes(First), CapitalsOnly) = CharacterCodes.LowerF And WordLetter(Bytes(First + 1), CapitalsOnly) = CharacterCodes.LowerA And WordLetter(Bytes(First + 2), CapitalsOnly) = CharacterCodes.LowerL And WordLetter(Bytes(First + 3), CapitalsOnly) = CharacterCodes.LowerS And WordLetter(Bytes(First + 4), CapitalsOnly) = CharacterCodes.LowerE
End Function

' Gives the Unicode scalar value that starts at Position and its width in bytes. The span has been
' validated by TrimSpan.
Private Function ScalarAt(ByRef Bytes() As Byte, ByVal Position As Long, ByVal Last As Long, ByRef ByteWidth As Long) As Long
    Dim Scalar As Long
    ByteWidth = 1
    Scalar = Bytes(Position)
    If Scalar >= FirstLeadByte Then Call Utf8.TryDecodeScalar(Bytes, Position, Last, Scalar, ByteWidth)
    ScalarAt = Scalar
End Function

' Moves Position past white space.
Private Sub SkipWhiteSpace(ByRef Bytes() As Byte, ByRef Position As Long, ByVal Last As Long)
    Dim ByteWidth As Long
    Do While Position < Last
        If Not WhiteSpace(ScalarAt(Bytes, Position, Last, ByteWidth)) Then Exit Sub
        Position = Position + ByteWidth
    Loop
End Sub

' Adds one character to the plain form of a number.
Private Sub AddCode(ByRef Plain() As Byte, ByRef Used As Long, ByVal Code As Long)
    Plain(Used) = Code
    Used = Used + 1
End Sub

' Copies the exponent of a written number, if one starts at Position, to the plain form: E or D
' in either case, a plus or minus sign if there is one, and at least one digit.
Private Function PlainExponent(ByRef Bytes() As Byte, ByRef Position As Long, ByVal Last As Long, ByRef Plain() As Byte, ByRef Used As Long) As Boolean
    Dim Code As Long
    Dim Digits As Long
    PlainExponent = True
    If Position = Last Then Exit Function
    Code = LowerAscii(Bytes(Position))
    If Code <> CharacterCodes.LowerE And Code <> CharacterCodes.LowerD Then Exit Function
    Call AddCode(Plain, Used, CharacterCodes.LowerE)
    Position = Position + 1
    If Position < Last Then
        Code = Bytes(Position)
        If Code = CharacterCodes.PlusSign Or Code = CharacterCodes.MinusSign Then
            Call AddCode(Plain, Used, Code)
            Position = Position + 1
        End If
    End If
    Do While Position < Last
        Code = Bytes(Position)
        If Code < CharacterCodes.Digit0 Or Code > CharacterCodes.Digit9 Then Exit Do
        Call AddCode(Plain, Used, Code)
        Digits = Digits + 1
        Position = Position + 1
    Loop
    If Digits = 0 Then PlainExponent = RecordError(ErrorNumbers.TypeMismatch)
End Function

' Copies the digits of a written number to the plain form. The decimal sign becomes a full stop and
' may stand once. The sign that groups digits is passed over wherever it stands after the first
' digit, as Visual Basic does: with a full stop as that sign, "1.5" is fifteen.
Private Function PlainDigits(ByRef Bytes() As Byte, ByRef Position As Long, ByVal Last As Long, ByVal DecimalSign As Long, ByVal GroupSign As Long, ByRef Plain() As Byte, ByRef Used As Long) As Boolean
    Dim Code As Long
    Dim ByteWidth As Long
    Dim Digits As Long
    Dim PointSeen As Boolean
    Do While Position < Last
        Code = ScalarAt(Bytes, Position, Last, ByteWidth)
        If Code >= CharacterCodes.Digit0 And Code <= CharacterCodes.Digit9 Then
            Call AddCode(Plain, Used, Code)
            Digits = Digits + 1
        ElseIf Code = DecimalSign Then
            If PointSeen Then PlainDigits = RecordError(ErrorNumbers.TypeMismatch): Exit Function
            PointSeen = True
            Call AddCode(Plain, Used, CharacterCodes.Period)
        ElseIf Code = GroupSign Then
            If Digits = 0 Then PlainDigits = RecordError(ErrorNumbers.TypeMismatch): Exit Function
        Else
            Exit Do
        End If
        Position = Position + ByteWidth
    Loop
    If Digits = 0 Then PlainDigits = RecordError(ErrorNumbers.TypeMismatch): Exit Function
    PlainDigits = True
End Function

' Rewrites a decimal number, written as Visual Basic reads one, into the invariant form that
' Describe takes: a sign, digits with a full stop among them, and an exponent after e. The written
' number may be negative in one of three ways: a minus sign before it, a minus sign after it, or
' parentheses around it. White space may stand between such a mark and the number. The bytes from
' First up to Last have no white space at either end.
Private Function PlainDecimal(ByRef Bytes() As Byte, ByVal First As Long, ByVal Last As Long, ByVal DecimalSign As Long, ByVal GroupSign As Long, ByRef Plain() As Byte, ByRef Used As Long) As Boolean
    Dim Position As Long
    Dim Code As Long
    Dim Enclosed As Boolean
    Dim Signed As Boolean
    Dim Negative As Boolean
    If Not BufferPrimitives.TryResizeBytes(Plain, Last - First + 1, False) Then Exit Function
    Used = 1
    Position = First
    Code = Bytes(Position)
    If Code = CharacterCodes.OpenParenthesis Then Enclosed = True: Negative = True
    If Code = CharacterCodes.PlusSign Or Code = CharacterCodes.MinusSign Then Signed = True: Negative = Code = CharacterCodes.MinusSign
    If Enclosed Or Signed Then
        Position = Position + 1
        Call SkipWhiteSpace(Bytes, Position, Last)
    End If
    If Not PlainDigits(Bytes, Position, Last, DecimalSign, GroupSign, Plain, Used) Then Exit Function
    If Not PlainExponent(Bytes, Position, Last, Plain, Used) Then Exit Function
    Call SkipWhiteSpace(Bytes, Position, Last)
    If Position < Last Then
        Code = Bytes(Position)
        If Enclosed Then
            If Code = CharacterCodes.CloseParenthesis Then Enclosed = False: Position = Position + 1
        ElseIf Not Signed Then
            If Code = CharacterCodes.PlusSign Or Code = CharacterCodes.MinusSign Then Negative = Code = CharacterCodes.MinusSign: Position = Position + 1
        End If
    End If
    If Enclosed Or Position <> Last Then PlainDecimal = RecordError(ErrorNumbers.TypeMismatch): Exit Function
    Plain(0) = CharacterCodes.PlusSign
    If Negative Then Plain(0) = CharacterCodes.MinusSign
    PlainDecimal = True
End Function

' Reads a whole number written with &H and hexadecimal digits, or with &O or & alone and octal
' digits, as Visual Basic reads one in a text. It takes no sign. The digits are a pattern of at
' most 64 bits, given as its upper and lower 32 bits.
Private Function RadixHalves(ByRef Bytes() As Byte, ByVal First As Long, ByVal Last As Long, ByRef High As LongLong, ByRef Low As LongLong) As Boolean
    Dim Position As Long
    Dim Radix As Long
    Dim Code As Long
    Dim Value As Long
    Position = First + 1
    Radix = OctalRadix
    If Position < Last Then
        Code = LowerAscii(Bytes(Position))
        If Code = CharacterCodes.LowerH Then Radix = HexadecimalRadix
        If Code = CharacterCodes.LowerH Or Code = CharacterCodes.LowerO Then Position = Position + 1
    End If
    If Position = Last Then RadixHalves = RecordError(ErrorNumbers.TypeMismatch): Exit Function
    High = 0
    Low = 0
    Do While Position < Last
        Value = Digit(Bytes(Position))
        If Value < 0 Or Value >= Radix Then RadixHalves = RecordError(ErrorNumbers.TypeMismatch): Exit Function
        Low = (Low * Radix) + Value
        High = (High * Radix) + (Low \ HalfPatterns)
        Low = Low Mod HalfPatterns
        If High >= HalfPatterns Then RadixHalves = RecordError(ErrorNumbers.Overflow): Exit Function
        Position = Position + 1
    Loop
    RadixHalves = True
End Function

' Reads the pattern of bits of a whole number written with &H and hexadecimal digits, or with &O
' or & alone and octal digits, and gives its upper and lower 32 bits. The text holds nothing else:
' no sign, no white space and no type character. A text that is not such a number is error 13 and
' a pattern of more than 64 bits error 6.
Public Function TryParsePattern(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long, ByRef High As LongLong, ByRef Low As LongLong) As Boolean
    On Error GoTo Failed
    If Count < 2 Then TryParsePattern = RecordError(ErrorNumbers.TypeMismatch): Exit Function
    If Bytes(Offset) <> CharacterCodes.Ampersand Then TryParsePattern = RecordError(ErrorNumbers.TypeMismatch): Exit Function
    TryParsePattern = RadixHalves(Bytes, Offset, Offset + Count, High, Low)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The number that such a pattern of bits stands for in a variable whose largest value is Maximum.
' As in Visual Basic the pattern is signed: one of at most 16 bits is an Integer when the variable
' is an Integer (&HFFFF is -1 there and 65535 elsewhere), one of at most 32 bits is a Long
' (&HFFFFFFFF is -1), and a longer one is a LongLong, which only a LongLong variable or a
' floating-point variable can take.
Private Function RadixValue(ByVal High As LongLong, ByVal Low As LongLong, ByVal Maximum As LongLong, ByRef Value As LongLong) As Boolean
    If High = 0 Then
        Value = Low
        If Maximum = IntegerLargest And Low < IntegerPatterns Then
            If Low > IntegerLargest Then Value = Low - IntegerPatterns
        ElseIf Low > LongLargest Then
            Value = Low - HalfPatterns
        End If
        RadixValue = True
        Exit Function
    End If
    If Maximum <= LongLargest Then RadixValue = RecordError(ErrorNumbers.Overflow): Exit Function
    If High > LongLargest Then High = High - HalfPatterns
    Value = (High * HalfPatterns) + Low
    RadixValue = True
End Function

' Reads a floating-point number from text as Visual Basic does when a String is given to a Single
' or a Double, and gives its IEEE bits. DecimalSign and GroupSign are the Unicode scalar values of
' the sign before the decimals and of the sign that groups digits; the caller takes them from the
' regional settings. White space around the number is passed over.
Public Function TryParseWrittenFloating(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long, ByVal DecimalSign As Long, ByVal GroupSign As Long, ByVal BitWidth As Long, ByRef Value As LongLong) As Boolean
    Dim First As Long
    Dim Last As Long
    Dim Used As Long
    Dim High As LongLong
    Dim Low As LongLong
    Dim Whole As LongLong
    Dim Plain() As Byte
    Dim Shown(0 To 19) As Byte
    On Error GoTo Failed
    If Not TrimSpan(Bytes, Offset, Count, First, Last) Then Exit Function
    If Bytes(First) = CharacterCodes.Ampersand Then
        If Not RadixHalves(Bytes, First, Last, High, Low) Then Exit Function
        If Not RadixValue(High, Low, LongLongLargest, Whole) Then Exit Function
        If Not ByteText.TryAppendInteger(Shown, Used, Whole) Then Exit Function
        TryParseWrittenFloating = TryParseFloating(Shown, 0, Used, BitWidth, Value)
        Exit Function
    End If
    If Not PlainDecimal(Bytes, First, Last, DecimalSign, GroupSign, Plain, Used) Then Exit Function
    TryParseWrittenFloating = TryParseFloating(Plain, 0, Used, BitWidth, Value)
    Exit Function
Failed:
    TryParseWrittenFloating = False
End Function

' Reads a whole number in the same way, for a variable that holds the numbers from Minimum to
' Maximum. A number with decimals is rounded to the nearest whole number, and one that lies in the
' middle goes to the even one.
Public Function TryParseWrittenInteger(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long, ByVal DecimalSign As Long, ByVal GroupSign As Long, ByVal Minimum As LongLong, ByVal Maximum As LongLong, ByRef Value As LongLong) As Boolean
    Dim First As Long
    Dim Last As Long
    Dim Used As Long
    Dim High As LongLong
    Dim Low As LongLong
    Dim Whole As LongLong
    Dim Plain() As Byte
    On Error GoTo Failed
    If Minimum > Maximum Then TryParseWrittenInteger = RecordError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Not TrimSpan(Bytes, Offset, Count, First, Last) Then Exit Function
    If Bytes(First) = CharacterCodes.Ampersand Then
        If Not RadixHalves(Bytes, First, Last, High, Low) Then Exit Function
        If Not RadixValue(High, Low, Maximum, Whole) Then Exit Function
        If Whole < Minimum Or Whole > Maximum Then TryParseWrittenInteger = RecordError(ErrorNumbers.Overflow): Exit Function
        Value = Whole
        TryParseWrittenInteger = True
        Exit Function
    End If
    If Not PlainDecimal(Bytes, First, Last, DecimalSign, GroupSign, Plain, Used) Then Exit Function
    TryParseWrittenInteger = TryParseInteger(Plain, 0, Used, Minimum, Maximum, Value)
    Exit Function
Failed:
    TryParseWrittenInteger = False
End Function

' Reads a Boolean from text as Visual Basic does. The words True and False in any case, and
' #TRUE# and #FALSE# in capitals, are those values; white space around a word is not accepted.
' Any other text is read as a Double, and is True unless that number is zero. An empty text is no
' number, so it is a type mismatch like any other text that is none.
Public Function TryParseWrittenBoolean(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long, ByVal DecimalSign As Long, ByVal GroupSign As Long, ByRef Value As Boolean) As Boolean
    Dim First As Long
    Dim Last As Long
    Dim Bits As LongLong
    On Error GoTo Failed
    If Not TrimSpan(Bytes, Offset, Count, First, Last) Then Exit Function
    First = Offset
    Last = Offset + Count
    If Bytes(First) = CharacterCodes.NumberSign And Bytes(Last - 1) = CharacterCodes.NumberSign And Count > 2 Then
        If SpellsTrue(Bytes, First + 1, Last - 1, True) Then Value = True: TryParseWrittenBoolean = True: Exit Function
        If SpellsFalse(Bytes, First + 1, Last - 1, True) Then Value = False: TryParseWrittenBoolean = True: Exit Function
    End If
    If SpellsTrue(Bytes, First, Last, False) Then Value = True: TryParseWrittenBoolean = True: Exit Function
    If SpellsFalse(Bytes, First, Last, False) Then Value = False: TryParseWrittenBoolean = True: Exit Function
    If Not TryParseWrittenFloating(Bytes, Offset, Count, DecimalSign, GroupSign, FloatFormats.DoubleBitWidth, Bits) Then Exit Function
    Value = Bits <> 0 And Bits <> LongLongMinimum
    TryParseWrittenBoolean = True
    Exit Function
Failed:
    TryParseWrittenBoolean = False
End Function
