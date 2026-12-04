Attribute VB_Name = "ConstantValues"
' Checks exact typed integer constants without executing invalid arithmetic or changing Err.

Private Intrinsic Function RecordError(ByVal Number As Long) As Boolean
Attribute RecordError.UBE_Primitive = "Error.Set"
End Function

' Error.Set deliberately rejects zero; clearing restores a previously clear record.
Private Sub RestoreError(ByVal Number As Long)
    Dim Restored As Boolean
    If Number = 0 Then
        Err.Clear
    Else
        Restored = RecordError(Number)
    End If
End Sub

' Parses floating text while isolating diagnostics from the compiler thread's Err.
Public Function TryFloatingText(ByRef Source() As Byte, ByVal Start As Long, ByVal Count As Long, ByVal TypeCode As Long, ByRef Value As LongLong) As Boolean
    Dim PriorError As Long
    Dim BitWidth As Long
    Dim Status As Boolean
    Dim Restored As Boolean
    Dim Candidate As LongLong
    On Error GoTo Failed
    PriorError = Err.Number
    If TypeCode = SyntaxTokens.KwSingle Then BitWidth = 32
    If TypeCode = SyntaxTokens.KwDouble Then BitWidth = 64
    If BitWidth = 0 Then Exit Function
    Status = BinaryFloat.TryParse(Source, Start, Count, BitWidth, Candidate)
    RestoreError PriorError
    If Not Status Then Exit Function
    If Not Fits(Candidate, TypeCode) Then Exit Function
    Value = Candidate
    TryFloatingText = True
    Exit Function
Failed:
    RestoreError PriorError
End Function

' Reuses invariant text conversions while preserving the compiler thread's prior error.
Public Function TryTextValue(ByRef Text() As Byte, ByVal Start As Long, ByVal Length As Long, ByVal Destination As Long, ByRef Value As LongLong) As Boolean
    Dim PriorError As Long
    Dim Status As Boolean
    Dim Restored As Boolean
    Dim Truth As Boolean
    Dim Candidate As LongLong
    On Error GoTo Failed
    PriorError = Err.Number
    If Destination <> SyntaxTokens.KwBoolean And Not IsNumeric(Destination) Then Exit Function
    If Destination = SyntaxTokens.KwBoolean Then
        Status = InvariantNumbers.TryParseBoolean(Text, Start, Length, Truth)
        If Truth Then Candidate = -1
    ElseIf IsFloating(Destination) Then
        Status = TryFloatingText(Text, Start, Length, Destination, Candidate)
    Else
        Status = InvariantNumbers.TryParseInteger(Text, Start, Length, Minimum(Destination), Maximum(Destination), Candidate)
    End If
    RestoreError PriorError
    If Not Status Then Exit Function
    Value = Candidate
    TryTextValue = True
    Exit Function
Failed:
    RestoreError PriorError
End Function

' Returns the integer storage width, or zero for a noninteger type code.
Public Function IntegerWidth(ByVal TypeCode As Long) As Long
    If TypeCode = SyntaxTokens.KwByte Then IntegerWidth = 8
    If TypeCode = SyntaxTokens.KwInteger Then IntegerWidth = 16
    If TypeCode = SyntaxTokens.KwLong Then IntegerWidth = 32
    If TypeCode = SyntaxTokens.KwLongLong Then IntegerWidth = 64
End Function

' Identifies IEEE scalar domains without conflating their payloads with integers.
Public Function IsFloating(ByVal TypeCode As Long) As Boolean
    IsFloating = TypeCode = SyntaxTokens.KwSingle Or TypeCode = SyntaxTokens.KwDouble
End Function

' Identifies admitted numeric scalar types; Boolean retains its separate logical domain.
Public Function IsNumeric(ByVal TypeCode As Long) As Boolean
    IsNumeric = IntegerWidth(TypeCode) <> 0 Or IsFloating(TypeCode)
End Function

Public Function FloatingWidth(ByVal TypeCode As Long) As Long
    If TypeCode = SyntaxTokens.KwSingle Then FloatingWidth = 32
    If TypeCode = SyntaxTokens.KwDouble Then FloatingWidth = 64
End Function

' Converts IEEE payloads with the same ordinary UBE algorithms as runtime text support.
Private Function FloatingConvert(ByVal InputValue As LongLong, ByVal SourceType As Long, ByVal DestinationType As Long, ByRef Value As LongLong) As Boolean
    Dim PriorError As Long
    Dim Restored As Boolean
    Dim Status As Boolean
    Dim Candidate As LongLong
    Dim Negative As Boolean
    Dim Significand As LongLong
    Dim Exponent As Long
    Dim Kind As Long
    On Error GoTo Failed
    PriorError = Err.Number
    If IsFloating(SourceType) Then
        If IsFloating(DestinationType) Then
            Status = BinaryFloatValues.TryConvertWidth(InputValue, FloatingWidth(SourceType), FloatingWidth(DestinationType), Candidate)
        ElseIf DestinationType = SyntaxTokens.KwBoolean Then
            Status = BinaryFloatValues.TryDecode(InputValue, FloatingWidth(SourceType), Negative, Significand, Exponent, Kind)
            If Kind <> 0 Then Status = False
            If Significand <> 0 Then Candidate = -1
        Else
            Status = BinaryFloatValues.TryToInteger(InputValue, FloatingWidth(SourceType), Candidate)
            If Status Then Status = Fits(Candidate, DestinationType)
        End If
    ElseIf IsFloating(DestinationType) Then
        Status = BinaryFloatValues.TryFromInteger(InputValue, FloatingWidth(DestinationType), Candidate)
    End If
    RestoreError PriorError
    If Not Status Then Exit Function
    If Not Fits(Candidate, DestinationType) Then Exit Function
    Value = Candidate
    FloatingConvert = True
    Exit Function
Failed:
    RestoreError PriorError
End Function

' Promotes Byte operations to Integer and preserves other admitted scalar domains.
Public Function PromotedType(ByVal TypeCode As Long) As Long
    On Error GoTo Failed
    If TypeCode = SyntaxTokens.KwByte Then PromotedType = SyntaxTokens.KwInteger: Exit Function
    If TypeCode = SyntaxTokens.KwBoolean Or IsNumeric(TypeCode) Then PromotedType = TypeCode
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The kind in which two values meet, as in Visual Basic 6: the wider of two whole numbers (two
' Bytes stay a Byte), a Double as soon as one is a Double, and for a Single a Single with a Byte,
' an Integer or a Single and a Double with a Long or a LongLong. Two Booleans meet as a Boolean; a
' Boolean and a number have no common kind.
Public Function BinaryType(ByVal LeftType As Long, ByVal RightType As Long) As Long
    Dim A As Long
    Dim B As Long
    On Error GoTo Failed
    If LeftType = SyntaxTokens.KwBoolean And RightType = SyntaxTokens.KwBoolean Then BinaryType = SyntaxTokens.KwBoolean: Exit Function
    If IsNumeric(LeftType) And IsNumeric(RightType) Then
        If LeftType = SyntaxTokens.KwDouble Or RightType = SyntaxTokens.KwDouble Then BinaryType = SyntaxTokens.KwDouble: Exit Function
        If IsFloating(LeftType) Or IsFloating(RightType) Then
            BinaryType = SyntaxTokens.KwSingle
            If IntegerWidth(LeftType) >= 32 Or IntegerWidth(RightType) >= 32 Then BinaryType = SyntaxTokens.KwDouble
            Exit Function
        End If
    End If
    A = IntegerWidth(LeftType)
    B = IntegerWidth(RightType)
    If A = 0 Or B = 0 Then Exit Function
    BinaryType = SyntaxTokens.KwByte
    If A = 16 Or B = 16 Then BinaryType = SyntaxTokens.KwInteger
    If A = 32 Or B = 32 Then BinaryType = SyntaxTokens.KwLong
    If A = 64 Or B = 64 Then BinaryType = SyntaxTokens.KwLongLong
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Returns the minimum admitted numeric representation for a known scalar type.
Public Function Minimum(ByVal TypeCode As Long) As LongLong
    If TypeCode = SyntaxTokens.KwBoolean Then Minimum = -1
    If TypeCode = SyntaxTokens.KwInteger Then Minimum = -32768
    If TypeCode = SyntaxTokens.KwLong Then Minimum = -2147483648&&
    If TypeCode = SyntaxTokens.KwLongLong Then Minimum = -9223372036854775808&&
End Function

' Returns the maximum admitted numeric representation for a known scalar type.
Public Function Maximum(ByVal TypeCode As Long) As LongLong
    If TypeCode = SyntaxTokens.KwByte Then Maximum = 255
    If TypeCode = SyntaxTokens.KwInteger Then Maximum = 32767
    If TypeCode = SyntaxTokens.KwLong Then Maximum = 2147483647
    If TypeCode = SyntaxTokens.KwLongLong Then Maximum = 9223372036854775807&&
End Function

' Validates the complete source scalar representation before operating on it.
Private Function Fits(ByVal Value As LongLong, ByVal TypeCode As Long) As Boolean
    On Error GoTo Failed
    If TypeCode = SyntaxTokens.KwDouble Then Fits = (Value And 9218868437227405312&&) <> 9218868437227405312&&: Exit Function
    If TypeCode = SyntaxTokens.KwSingle Then Fits = Value >= 0 And Value <= 4294967295&& And (Value And 2139095040&&) <> 2139095040&&: Exit Function
    If TypeCode <> SyntaxTokens.KwBoolean And IntegerWidth(TypeCode) = 0 Then Exit Function
    Fits = Value >= Minimum(TypeCode) And Value <= Maximum(TypeCode)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The kind of a whole number worked out from numbers written in the program: the kind Visual Basic 6
' works in when the result fits it, and otherwise the next wider kind that holds it. Visual Basic 6
' raises error 6 there (30000 + 30000 in two Integers); a result known when the program is built
' is not held to the kind of the numbers it was written with.
Private Function WidenedType(ByVal Value As LongLong, ByVal TypeCode As Long) As Long
    Dim Selected As Long
    Selected = TypeCode
    If Selected = SyntaxTokens.KwByte Then
        If Value < 0 Or Value > 255 Then Selected = SyntaxTokens.KwInteger
    End If
    If Selected = SyntaxTokens.KwInteger Then
        If Value < -32768 Or Value > 32767 Then Selected = SyntaxTokens.KwLong
    End If
    If Selected = SyntaxTokens.KwLong Then
        If Value < -2147483648&& Or Value > 2147483647 Then Selected = SyntaxTokens.KwLongLong
    End If
    WidenedType = Selected
End Function

' Checks a scalar conversion, preserving the output and Err for an ordinary rejected constant.
Public Function TryConvert(ByVal InputValue As LongLong, ByVal SourceType As Long, ByVal DestinationType As Long, ByRef Value As LongLong, ByRef Reason As Long) As Boolean
    Dim Candidate As LongLong
    On Error GoTo Failed
    Reason = 3
    If Not Fits(InputValue, SourceType) Then Exit Function
    If SourceType = DestinationType Then Value = InputValue: Reason = 0: TryConvert = True: Exit Function
    If IsFloating(SourceType) Or IsFloating(DestinationType) Then
        Reason = 2
        If Not FloatingConvert(InputValue, SourceType, DestinationType, Candidate) Then Exit Function
        Value = Candidate
        Reason = 0
        TryConvert = True
        Exit Function
    End If
    If DestinationType <> SyntaxTokens.KwBoolean And IntegerWidth(DestinationType) = 0 Then Exit Function
    Candidate = InputValue
    If DestinationType = SyntaxTokens.KwBoolean Then
        Candidate = 0
        If InputValue <> 0 Then Candidate = -1
    Else
        Reason = 2
        ' True is 255 in a Byte, as in Visual Basic 6.
        If SourceType = SyntaxTokens.KwBoolean And DestinationType = SyntaxTokens.KwByte And Candidate <> 0 Then Candidate = 255
        If Not Fits(Candidate, DestinationType) Then Exit Function
    End If
    Value = Candidate
    Reason = 0
    TryConvert = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Decodes decimal magnitude negatively so signed minimum never needs a positive intermediate.
Private Function DecimalValue(ByRef Source() As Byte, ByVal Start As Long, ByVal Finish As Long, ByVal Negated As Boolean, ByRef Value As LongLong, ByRef Reason As Long) As Boolean
    Dim Accumulator As LongLong
    Dim Twice As LongLong
    Dim Eight As LongLong
    Dim Digit As LongLong
    Dim LastDigit As LongLong
    LastDigit = 7
    Dim Cursor As Long
    On Error GoTo Failed
    Reason = 1
    If Start >= Finish Then Exit Function
    Cursor = Start
    Do While Cursor < Finish
        Digit = Source(Cursor)
        If Digit < 48 Or Digit > 57 Then Exit Function
        Cursor = Cursor + 1
    Loop
    If Negated Then LastDigit = 8
    Do While Start < Finish
        Digit = Source(Start)
        Digit = Digit - 48
        Reason = 2
        If Accumulator < -922337203685477580&& Then Exit Function
        If Accumulator = -922337203685477580&& Then
            If Digit > LastDigit Then Exit Function
        End If
        Twice = Accumulator + Accumulator
        Eight = Twice + Twice
        Eight = Eight + Eight
        Accumulator = Eight + Twice
        Accumulator = Accumulator - Digit
        Reason = 1
        Start = Start + 1
    Loop
    If Not Negated Then Accumulator = -Accumulator
    Value = Accumulator
    Reason = 0
    DecimalValue = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reads a whole number written with &H and hexadecimal digits or with &O and octal digits. As in
' Visual Basic 6 the digits are a pattern of bits with a sign: one of at most 16 bits is an Integer
' (&HFFFF is -1) and one of at most 32 bits a Long (&HFFFFFFFF is -1). A longer one, which Visual
' Basic 6 does not have, is a LongLong. A type character after the digits names the kind, and the
' pattern must fit it: &HFFFF& is the Long 65535.
Private Function BasedLiteral(ByRef Source() As Byte, ByVal Start As Long, ByVal Finish As Long, ByVal Negated As Boolean, ByRef Value As LongLong, ByRef TypeCode As Long, ByRef Reason As Long) As Boolean
    Dim PriorError As Long
    Dim Status As Boolean
    Dim Selected As Long
    Dim High As LongLong
    Dim Low As LongLong
    Dim Candidate As LongLong
    On Error GoTo Failed
    PriorError = Err.Number
    Reason = 1
    If Source(Finish - 1) = 37 Then Selected = SyntaxTokens.KwInteger
    If Source(Finish - 1) = 38 Then Selected = SyntaxTokens.KwLong
    If Selected <> 0 Then
        Finish = Finish - 1
        If Selected = SyntaxTokens.KwLong And Source(Finish - 1) = 38 Then
            Selected = SyntaxTokens.KwLongLong
            Finish = Finish - 1
        End If
    End If
    Status = InvariantNumbers.TryParsePattern(Source, Start, Finish - Start, High, Low)
    If Not Status Then
        If Err.Number = 6 Then Reason = 2
    End If
    RestoreError PriorError
    If Not Status Then Exit Function
    Reason = 2
    If Selected = 0 Then
        Selected = SyntaxTokens.KwLongLong
        If High = 0 Then
            Selected = SyntaxTokens.KwLong
            If Low < 65536&& Then Selected = SyntaxTokens.KwInteger
        End If
    End If
    If Selected <> SyntaxTokens.KwLongLong And High <> 0 Then Exit Function
    Candidate = Low
    If Selected = SyntaxTokens.KwInteger Then
        If Low >= 65536&& Then Exit Function
        If Low >= 32768&& Then Candidate = Low - 65536&&
    ElseIf Selected = SyntaxTokens.KwLong Then
        If Low >= 2147483648&& Then Candidate = Low - 4294967296&&
    Else
        If High >= 2147483648&& Then High = High - 4294967296&&
        Candidate = (High * 4294967296&&) + Low
    End If
    If Negated Then
        If Not TryUnary(SyntaxTokens.SymMinus, Candidate, Selected, Candidate, Selected, Reason) Then Exit Function
    End If
    Value = Candidate
    TypeCode = Selected
    Reason = 0
    BasedLiteral = True
    Exit Function
Failed:
    RestoreError PriorError
End Function

' Reads one number as it is written in a program and tells its kind, as Visual Basic 6 does. A type
' character names the kind. Without one, a number with a fraction or an exponent is a Double, and a
' whole number is an Integer when it is at most 32767, a Long when it is at most 2147483647 and a
' Double above that. The minus sign before a number is not part of it, so -32768 is a Long.
' Negated asks for the number with that sign, which is the only way to write the lowest LongLong.
Public Function TryLiteral(ByRef Source() As Byte, ByRef Token As SourceScanner.SourceToken, ByVal Negated As Boolean, ByRef Value As LongLong, ByRef TypeCode As Long, ByRef Reason As Long) As Boolean
    Dim Size As Long
    Dim Finish As Long
    Dim Suffix As Long
    Dim Selected As Long
    Dim Candidate As LongLong
    Dim Probe As Long
    Dim Cursor As Long
    Dim RealNumber As Boolean
    On Error GoTo Failed
    Reason = 3
    Size = BufferPrimitives.ByteStorageLength(Source)
    If Size > 0 Then Probe = Source(0): Probe = Source(Size - 1)
    If Token.ByteStart < 0 Or Token.ByteLength <= 0 Then Exit Function
    If Token.ByteStart > Size Then Exit Function
    If Token.ByteLength > Size - Token.ByteStart Then Exit Function
    Reason = 1
    If Token.Kind <> SourceScanner.NumberToken Then Exit Function
    Finish = Token.ByteStart + Token.ByteLength
    If Source(Token.ByteStart) = 38 Then
        TryLiteral = BasedLiteral(Source, Token.ByteStart, Finish, Negated, Value, TypeCode, Reason)
        Exit Function
    End If
    Suffix = Source(Finish - 1)
    If Suffix = 33 Then Selected = SyntaxTokens.KwSingle
    If Suffix = 35 Then Selected = SyntaxTokens.KwDouble
    Cursor = Token.ByteStart
    Do While Cursor < Finish
        If Source(Cursor) = 46 Or Source(Cursor) = 69 Or Source(Cursor) = 101 Then RealNumber = True
        Cursor = Cursor + 1
    Loop
    If IsFloating(Selected) Or RealNumber Then
        If Selected <> 0 Then Finish = Finish - 1
        If Selected = 0 Then Selected = SyntaxTokens.KwDouble
    ElseIf Suffix >= 48 And Suffix <= 57 Then
        If DecimalValue(Source, Token.ByteStart, Finish, Negated, Candidate, Reason) Then
            Selected = SyntaxTokens.KwLong
            If Candidate >= -32767&& And Candidate <= 32767&& Then Selected = SyntaxTokens.KwInteger
            If Candidate < -2147483647&& Or Candidate > 2147483647&& Then Selected = SyntaxTokens.KwDouble
        ElseIf Reason = 2 Then
            Selected = SyntaxTokens.KwDouble
        Else
            Exit Function
        End If
        If Selected <> SyntaxTokens.KwDouble Then
            Value = Candidate
            TypeCode = Selected
            Reason = 0
            TryLiteral = True
            Exit Function
        End If
        Reason = 1
    End If
    If IsFloating(Selected) Then
        If Not TryFloatingText(Source, Token.ByteStart, Finish - Token.ByteStart, Selected, Candidate) Then Exit Function
        If Negated Then
            If Not TryUnary(SyntaxTokens.SymMinus, Candidate, Selected, Candidate, Selected, Reason) Then Exit Function
        End If
        Value = Candidate
        TypeCode = Selected
        Reason = 0
        TryLiteral = True
        Exit Function
    End If
    If Suffix = 37 Then Selected = SyntaxTokens.KwInteger
    If Suffix = 38 Then Selected = SyntaxTokens.KwLong
    If Selected = 0 Then Exit Function
    Finish = Finish - 1
    If Suffix = 38 And Finish > Token.ByteStart Then
        If Source(Finish - 1) = 38 Then
            Selected = SyntaxTokens.KwLongLong
            Finish = Finish - 1
        End If
    End If
    If Not DecimalValue(Source, Token.ByteStart, Finish, Negated, Candidate, Reason) Then Exit Function
    Reason = 2
    If Not Fits(Candidate, Selected) Then Exit Function
    Value = Candidate
    TypeCode = Selected
    Reason = 0
    TryLiteral = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Checks unary operations in their promoted type, including signed-minimum negation.
Public Function TryUnary(ByVal Operator As Long, ByVal InputValue As LongLong, ByVal InputType As Long, ByRef Value As LongLong, ByRef TypeCode As Long, ByRef Reason As Long) As Boolean
    Dim Selected As Long
    Dim Candidate As LongLong
    On Error GoTo Failed
    Reason = 3
    If Not Fits(InputValue, InputType) Then Exit Function
    Selected = PromotedType(InputType)
    Reason = 1
    If IsFloating(InputType) And Operator = SyntaxTokens.KwNot Then
        ' Not makes a whole number of a value with a fraction first: a Long, as in Visual Basic 6, or
        ' a LongLong when the value is too large for a Long.
        Selected = SyntaxTokens.KwLong
        If Not TryConvert(InputValue, InputType, Selected, Candidate, Reason) Then
            Selected = SyntaxTokens.KwLongLong
            If Not TryConvert(InputValue, InputType, Selected, Candidate, Reason) Then Exit Function
        End If
        Value = Not Candidate
        TypeCode = Selected
        Reason = 0
        TryUnary = True
        Exit Function
    End If
    If IsFloating(InputType) Then
        If Operator <> SyntaxTokens.SymPlus And Operator <> SyntaxTokens.SymMinus Then Exit Function
        Candidate = InputValue
        If Operator = SyntaxTokens.SymMinus Then
            If InputType = SyntaxTokens.KwSingle Then
                If Candidate >= 2147483648&& Then
                    Candidate = Candidate - 2147483648&&
                Else
                    Candidate = Candidate + 2147483648&&
                End If
            Else
                If Candidate < 0 Then
                    Candidate = Candidate - -9223372036854775808&&
                Else
                    Candidate = Candidate + -9223372036854775808&&
                End If
            End If
        End If
        Value = Candidate
        TypeCode = InputType
        Reason = 0
        TryUnary = True
        Exit Function
    End If
    If Operator = SyntaxTokens.KwNot Then
        Candidate = Not InputValue
        ' Not keeps a Byte a Byte, as in Visual Basic 6: its eight bits are turned over.
        If InputType = SyntaxTokens.KwByte Then
            Selected = InputType
            Candidate = 255 - InputValue
        End If
    ElseIf Operator = SyntaxTokens.SymPlus Or Operator = SyntaxTokens.SymMinus Then
        Candidate = InputValue
        ' The plus sign leaves the value as it is.
        If Operator = SyntaxTokens.SymPlus Then Selected = InputType
        If Operator = SyntaxTokens.SymMinus Then
            ' The opposite of a Boolean is a number, as in Visual Basic 6: -True is 1.
            If Selected = SyntaxTokens.KwBoolean Then Selected = SyntaxTokens.KwInteger
            Reason = 2
            If InputValue = Minimum(SyntaxTokens.KwLongLong) Then Exit Function
            Candidate = -InputValue
            Selected = WidenedType(Candidate, Selected)
        End If
    Else
        Exit Function
    End If
    Value = Candidate
    TypeCode = Selected
    Reason = 0
    TryUnary = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether an operator works on the bits of two whole numbers.
Public Function IsLogical(ByVal Operator As Long) As Boolean
    IsLogical = Operator = SyntaxTokens.KwAnd Or Operator = SyntaxTokens.KwOr Or Operator = SyntaxTokens.KwXor Or Operator = SyntaxTokens.KwEqv Or Operator = SyntaxTokens.KwImp
End Function

' The kind in which an operator works on two kinds of value, or zero when it cannot. As in Visual
' Basic 6: ^ works in Double; / in Double, or in Single when the two meet as a Single; \ and Mod
' on a value with a fraction make both whole numbers first, of the kind Long, or LongLong when one
' of them is a LongLong, and so do And, Or, Xor, Eqv and Imp. Two Booleans stay Booleans under
' those five and in a comparison; anywhere else a Boolean is the Integer -1 or 0.
' +, -, *, \ and Mod on whole numbers work in Long at least.
Public Function BinaryDomain(ByVal Operator As Long, ByVal LeftType As Long, ByVal RightType As Long) As Long
    Dim Selected As Long
    Dim Logical As Boolean
    Dim Comparison As Boolean
    Logical = IsLogical(Operator)
    Comparison = Operator = SyntaxTokens.SymEqual Or Operator = SyntaxTokens.SymNotEqual Or Operator = SyntaxTokens.SymLess Or Operator = SyntaxTokens.SymGreater Or Operator = SyntaxTokens.SymLessEqual Or Operator = SyntaxTokens.SymGreaterEqual
    If LeftType = SyntaxTokens.KwBoolean And RightType = SyntaxTokens.KwBoolean Then
        If Logical Or Comparison Then BinaryDomain = SyntaxTokens.KwBoolean: Exit Function
    End If
    If LeftType = SyntaxTokens.KwBoolean Then LeftType = SyntaxTokens.KwInteger
    If RightType = SyntaxTokens.KwBoolean Then RightType = SyntaxTokens.KwInteger
    Selected = BinaryType(LeftType, RightType)
    If Selected = 0 Then Exit Function
    If Logical Then
        If IsFloating(Selected) Then
            Selected = SyntaxTokens.KwLong
            If LeftType = SyntaxTokens.KwLongLong Or RightType = SyntaxTokens.KwLongLong Then Selected = SyntaxTokens.KwLongLong
        End If
    ElseIf Not Comparison Then
        If Operator = SyntaxTokens.SymCaret Then
            Selected = SyntaxTokens.KwDouble
        ElseIf Operator = SyntaxTokens.SymSlash Then
            If Selected <> SyntaxTokens.KwSingle Then Selected = SyntaxTokens.KwDouble
        ElseIf Operator = SyntaxTokens.SymBackslash Or Operator = SyntaxTokens.KwMod Then
            If IsFloating(Selected) Then
                Selected = SyntaxTokens.KwLong
                If LeftType = SyntaxTokens.KwLongLong Or RightType = SyntaxTokens.KwLongLong Then Selected = SyntaxTokens.KwLongLong
            End If
        ElseIf Operator <> SyntaxTokens.SymPlus And Operator <> SyntaxTokens.SymMinus And Operator <> SyntaxTokens.SymStar Then
            Exit Function
        End If
        ' Not as in Visual Basic 6, which works on two Bytes as a Byte and on two Integers as an
        ' Integer and raises error 6 above 255 and 32767: whole numbers are worked on as a Long.
        If Selected = SyntaxTokens.KwByte Or Selected = SyntaxTokens.KwInteger Then Selected = SyntaxTokens.KwLong
    End If
    BinaryDomain = Selected
End Function

' Allows unevaluated conditional operands to retain full operator type checking.
Public Function BinaryResultType(ByVal Operator As Long, ByVal LeftType As Long, ByVal RightType As Long) As Long
    Dim Selected As Long
    Selected = BinaryDomain(Operator, LeftType, RightType)
    If Selected = 0 Then Exit Function
    If Operator = SyntaxTokens.SymEqual Or Operator = SyntaxTokens.SymNotEqual Or Operator = SyntaxTokens.SymLess Or Operator = SyntaxTokens.SymGreater Or Operator = SyntaxTokens.SymLessEqual Or Operator = SyntaxTokens.SymGreaterEqual Then Selected = SyntaxTokens.KwBoolean
    BinaryResultType = Selected
End Function

' Folds admitted binary operations after checking overflow in the selected operation type.
Private Function FloatingBinary(ByVal Operator As Long, ByVal LeftValue As LongLong, ByVal LeftType As Long, ByVal RightValue As LongLong, ByVal RightType As Long, ByVal Selected As Long, ByRef Value As LongLong, ByRef TypeCode As Long, ByRef Reason As Long) As Boolean
    Dim LeftBits As LongLong
    Dim RightBits As LongLong
    Dim Candidate As LongLong
    Dim Operation As Long
    Dim Order As Long
    Dim Unordered As Boolean
    Dim Truth As Boolean
    Dim PriorError As Long
    Dim Restored As Boolean
    Dim Status As Boolean
    On Error GoTo Failed
    PriorError = Err.Number
    If Not TryConvert(LeftValue, LeftType, Selected, LeftBits, Reason) Then Exit Function
    If Not TryConvert(RightValue, RightType, Selected, RightBits, Reason) Then Exit Function
    Reason = 1
    If Operator = SyntaxTokens.SymPlus Then Operation = 1
    If Operator = SyntaxTokens.SymMinus Then Operation = 2
    If Operator = SyntaxTokens.SymStar Then Operation = 3
    If Operator = SyntaxTokens.SymSlash Then Operation = 4
    If Operation <> 0 Then
        Status = BinaryFloatMath.TryBinary(LeftBits, RightBits, FloatingWidth(Selected), Operation, Candidate)
    ElseIf Operator = SyntaxTokens.SymCaret Then
        Status = BinaryFloatPower.TryPower(LeftBits, RightBits, Candidate)
    Else
        If Operator <> SyntaxTokens.SymEqual And Operator <> SyntaxTokens.SymNotEqual And Operator <> SyntaxTokens.SymLess And Operator <> SyntaxTokens.SymGreater And Operator <> SyntaxTokens.SymLessEqual And Operator <> SyntaxTokens.SymGreaterEqual Then Exit Function
        Status = BinaryFloatMath.TryCompare(LeftBits, RightBits, FloatingWidth(Selected), Order, Unordered)
        If Not Unordered Then
            If Operator = SyntaxTokens.SymEqual Then Truth = Order = 0
            If Operator = SyntaxTokens.SymNotEqual Then Truth = Order <> 0
            If Operator = SyntaxTokens.SymLess Then Truth = Order < 0
            If Operator = SyntaxTokens.SymGreater Then Truth = Order > 0
            If Operator = SyntaxTokens.SymLessEqual Then Truth = Order <= 0
            If Operator = SyntaxTokens.SymGreaterEqual Then Truth = Order >= 0
        End If
        If Unordered Then Status = False
        If Truth Then Candidate = -1
        Selected = SyntaxTokens.KwBoolean
    End If
    Reason = 2
    If Not Status Then
        If Err.Number = 11 Then Reason = 4
    Else
        Status = Fits(Candidate, Selected)
    End If
    RestoreError PriorError
    If Not Status Then Exit Function
    Value = Candidate
    TypeCode = Selected
    Reason = 0
    FloatingBinary = True
    Exit Function
Failed:
    RestoreError PriorError
End Function

Public Function TryBinary(ByVal Operator As Long, ByVal LeftValue As LongLong, ByVal LeftType As Long, ByVal RightValue As LongLong, ByVal RightType As Long, ByRef Value As LongLong, ByRef TypeCode As Long, ByRef Reason As Long) As Boolean
    Dim Selected As Long
    Dim Candidate As LongLong
    Dim Low As LongLong
    Dim High As LongLong
    Dim Truth As Boolean
    Dim Comparison As Boolean
    On Error GoTo Failed
    Reason = 3
    If Not Fits(LeftValue, LeftType) Or Not Fits(RightValue, RightType) Then Exit Function
    Reason = 1
    Selected = BinaryDomain(Operator, LeftType, RightType)
    If Selected = 0 Then Exit Function
    If Operator = SyntaxTokens.SymBackslash Or Operator = SyntaxTokens.KwMod Or IsLogical(Operator) Then
        If IsFloating(LeftType) Or IsFloating(RightType) Then
            ' A value too large for a Long is made a LongLong.
            If Selected = SyntaxTokens.KwLong Then
                If Not TryConvert(LeftValue, LeftType, Selected, Candidate, Reason) Then Selected = SyntaxTokens.KwLongLong
                If Not TryConvert(RightValue, RightType, SyntaxTokens.KwLong, Candidate, Reason) Then Selected = SyntaxTokens.KwLongLong
            End If
            If Not TryConvert(LeftValue, LeftType, Selected, Candidate, Reason) Then Exit Function
            LeftValue = Candidate
            If Not TryConvert(RightValue, RightType, Selected, Candidate, Reason) Then Exit Function
            RightValue = Candidate
        End If
    End If
    If IsFloating(Selected) Then
        If FloatingBinary(Operator, LeftValue, LeftType, RightValue, RightType, Selected, Value, TypeCode, Reason) Then TryBinary = True: Exit Function
        ' A result too large for a Single is worked out as a Double.
        If Reason = 2 And Selected = SyntaxTokens.KwSingle Then TryBinary = FloatingBinary(Operator, LeftValue, LeftType, RightValue, RightType, SyntaxTokens.KwDouble, Value, TypeCode, Reason)
        Exit Function
    End If
    ' The result is worked out in the widest kind and then given the narrowest kind that holds it.
    Low = Minimum(SyntaxTokens.KwLongLong)
    High = Maximum(SyntaxTokens.KwLongLong)
    Reason = 2
    If Operator = SyntaxTokens.SymPlus Then
        If RightValue > 0 Then
            If LeftValue > High - RightValue Then Exit Function
        ElseIf RightValue < 0 Then
            If LeftValue < Low - RightValue Then Exit Function
        End If
        Candidate = LeftValue + RightValue
    ElseIf Operator = SyntaxTokens.SymMinus Then
        If RightValue > 0 Then
            If LeftValue < Low + RightValue Then Exit Function
        ElseIf RightValue < 0 Then
            If LeftValue > High + RightValue Then Exit Function
        End If
        Candidate = LeftValue - RightValue
    ElseIf Operator = SyntaxTokens.SymStar Then
        If LeftValue > 0 Then
            If RightValue > 0 Then
                If LeftValue > High \ RightValue Then Exit Function
            ElseIf RightValue < 0 Then
                If RightValue < Low \ LeftValue Then Exit Function
            End If
        ElseIf LeftValue < 0 Then
            If RightValue > 0 Then
                If LeftValue < Low \ RightValue Then Exit Function
            ElseIf RightValue < 0 Then
                If LeftValue < High \ RightValue Then Exit Function
            End If
        End If
        Candidate = LeftValue * RightValue
    ElseIf Operator = SyntaxTokens.SymBackslash Or Operator = SyntaxTokens.KwMod Then
        If RightValue = 0 Then Reason = 4: Exit Function
        If LeftValue = Low And RightValue = -1 Then
            If Operator = SyntaxTokens.SymBackslash Then Exit Function
            Candidate = 0
        ElseIf Operator = SyntaxTokens.SymBackslash Then
            Candidate = LeftValue \ RightValue
        Else
            Candidate = LeftValue Mod RightValue
        End If
    ElseIf Operator = SyntaxTokens.KwAnd Then
        Candidate = LeftValue And RightValue
    ElseIf Operator = SyntaxTokens.KwOr Then
        Candidate = LeftValue Or RightValue
    ElseIf Operator = SyntaxTokens.KwXor Then
        Candidate = (LeftValue Or RightValue) And Not (LeftValue And RightValue)
    ElseIf Operator = SyntaxTokens.KwEqv Then
        Candidate = Not ((LeftValue Or RightValue) And Not (LeftValue And RightValue))
    ElseIf Operator = SyntaxTokens.KwImp Then
        Candidate = (Not LeftValue) Or RightValue
    Else
        Comparison = True
        If Operator = SyntaxTokens.SymEqual Then
            Truth = LeftValue = RightValue
        ElseIf Operator = SyntaxTokens.SymNotEqual Then
            Truth = LeftValue <> RightValue
        ElseIf Operator = SyntaxTokens.SymLess Then
            Truth = LeftValue < RightValue
        ElseIf Operator = SyntaxTokens.SymGreater Then
            Truth = LeftValue > RightValue
        ElseIf Operator = SyntaxTokens.SymLessEqual Then
            Truth = LeftValue <= RightValue
        ElseIf Operator = SyntaxTokens.SymGreaterEqual Then
            Truth = LeftValue >= RightValue
        Else
            Reason = 1
            Exit Function
        End If
        If Truth Then Candidate = -1
    End If
    If Comparison Then
        Selected = SyntaxTokens.KwBoolean
    ElseIf Operator = SyntaxTokens.SymPlus Or Operator = SyntaxTokens.SymMinus Or Operator = SyntaxTokens.SymStar Or Operator = SyntaxTokens.SymBackslash Then
        Selected = WidenedType(Candidate, Selected)
    ElseIf Selected = SyntaxTokens.KwByte Then
        ' A Byte has no sign: Eqv and Imp turn its bits over, and the eight lowest are the result.
        Candidate = Candidate And 255
    End If
    Value = Candidate
    TypeCode = Selected
    Reason = 0
    TryBinary = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function
