Attribute VB_Name = "Conversion"
' The conversion functions of Visual Basic: CBool, CByte, CInt, CLng, CLngLng, CSng, CDbl, CStr and
' CVar, which give a value as another kind of value; Hex and Oct, which write a whole number in
' another base; Str and Val, which write and read a number with a full stop whatever the regional
' settings say; and Int and Fix, which take the fraction off a number.
'
' A function whose name starts with C does what an assignment to a variable of that kind does, so
' the rounding, the reading of a text and the errors are the ones of the language itself.
'
' A procedure without a handler skips a statement that fails, so each procedure here that can fail
' has a handler that passes the error on.

' What a Variant holds, as VariantPrimitives.GetTag tells it.
Private Const KindEmpty As Long = 0
Private Const KindInteger As Long = 2
Private Const KindSingle As Long = 4
Private Const KindDouble As Long = 5
Private Const KindString As Long = 8
Private Const KindBoolean As Long = 11
Private Const KindByte As Long = 17
Private Const KindLongLong As Long = 20

' How many patterns 16 and 32 bits have, and the first of each that is a negative number.
Private Const IntegerPatterns As LongLong = 65536&&
Private Const IntegerNegative As LongLong = 32768&&
Private Const LongPatterns As LongLong = 4294967296&&
Private Const LongNegative As LongLong = 2147483648&&

' From this size on every Double is a whole number.
Private Const WholeFrom As Double = 4503599627370496#

' The characters Val knows.
Private Const Tabulator As Long = 9
Private Const LineFeed As Long = 10
Private Const CarriageReturn As Long = 13
Private Const Space As Long = 32
Private Const PercentSign As Long = 37
Private Const Ampersand As Long = 38
Private Const PlusSign As Long = 43
Private Const MinusSign As Long = 45
Private Const FullStop As Long = 46
Private Const DigitZero As Long = 48
Private Const DigitNine As Long = 57
Private Const LetterE As Long = 101

' The three bytes of the wide space U+3000, which Val passes over as Visual Basic does.
Private Const WideSpaceFirst As Long = 227
Private Const WideSpaceRest As Long = 128

' A value as a Boolean: a number is True unless it is zero, and a text is the words True and False
' or a number.
Public Function CBool(ByVal Value As Variant) As Boolean
    On Error GoTo Failed
    CBool = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A value as a Byte. A number with a fraction goes to the nearest whole number, and one in the
' middle to the even one. Error 6 outside 0 to 255.
Public Function CByte(ByVal Value As Variant) As Byte
    On Error GoTo Failed
    CByte = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A value as an Integer, rounded as CByte rounds. Error 6 outside -32768 to 32767.
Public Function CInt(ByVal Value As Variant) As Integer
    On Error GoTo Failed
    CInt = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A value as a Long, rounded as CByte rounds. Error 6 outside the range of a Long.
Public Function CLng(ByVal Value As Variant) As Long
    On Error GoTo Failed
    CLng = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A value as a LongLong, rounded as CByte rounds. Error 6 outside the range of a LongLong.
Public Function CLngLng(ByVal Value As Variant) As LongLong
    On Error GoTo Failed
    CLngLng = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A value as a Single: the nearest number a Single can hold. Error 6 when it is too large.
Public Function CSng(ByVal Value As Variant) As Single
    On Error GoTo Failed
    CSng = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A value as a Double.
Public Function CDbl(ByVal Value As Variant) As Double
    On Error GoTo Failed
    CDbl = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A value as text, as an assignment to a String writes it: a number with a fraction has the
' decimal sign of the regional settings. A Variant that holds nothing is the empty text.
Public Function CStr(ByVal Value As Variant) As String
    On Error GoTo Failed
    If VariantPrimitives.GetTag(Value) <> KindEmpty Then CStr = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A value as a Variant that holds it.
Public Function CVar(ByVal Value As Variant) As Variant
    On Error GoTo Failed
    CVar = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A whole number written in the base 16 or 8, without a sign: a negative number is written as its
' pattern of bits. An Integer, a Byte and a Boolean have 16 bits and a LongLong has 64. Any other
' value is made a Long first, as CLng makes it, and has 32 bits.
Private Function InBase(ByVal Value As Variant, ByVal Base As Long) As String
    Dim Bytes(0 To 21) As Byte
    Dim Kind As Long
    Dim Narrow As Integer
    Dim Wide As Long
    Dim Pattern As LongLong
    Dim Negative As Boolean
    Dim Wanted As Long
    Dim Digit As Long
    Dim Index As Long
    Dim Count As Long
    Dim More As Boolean
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Value)
    If Kind = KindLongLong Then
        Pattern = Value
    ElseIf Kind = KindInteger Or Kind = KindBoolean Or Kind = KindByte Then
        Narrow = Value
        Pattern = Narrow
        If Pattern < 0 Then Pattern = Pattern + IntegerPatterns
    ElseIf Kind <> KindEmpty Then
        Wide = Value
        Pattern = Wide
        If Pattern < 0 Then Pattern = Pattern + LongPatterns
    End If
    ' Only a LongLong is still negative here. All of its 64 bits are written: 16 digits in the
    ' base 16, and 22 in the base 8, of which the first is the one bit that is left over.
    Negative = Pattern < 0
    Wanted = 16
    If Base = 8 Then Wanted = 22
    Index = 22
    More = True
    Do While More
        Digit = Pattern Mod Base
        If Digit < 0 Then Digit = Digit + Base
        Pattern = (Pattern - Digit) \ Base
        Index = Index - 1
        If Digit < 10 Then
            Bytes(Index) = DigitZero + Digit
        Else
            Bytes(Index) = 55 + Digit
        End If
        Count = Count + 1
        If Negative Then
            More = Count < Wanted
        Else
            More = Pattern <> 0
        End If
    Loop
    If Negative And Base = 8 Then Bytes(Index) = DigitZero + 1
    InBase = Text.FromUtf8(Bytes, Index, Count)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A whole number in hexadecimal digits, as InBase describes: Hex(255) is FF and Hex(-1) is FFFF.
Public Function Hex(ByVal Value As Variant) As String
    On Error GoTo Failed
    Hex = InBase(Value, 16)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A whole number in octal digits, as InBase describes: Oct(8) is 10.
Public Function Oct(ByVal Value As Variant) As String
    On Error GoTo Failed
    Oct = InBase(Value, 8)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A number as text with a full stop whatever the regional settings say, without a zero before the
' full stop, and with a space before a number that is not negative: Str(0.5) is " .5". A text is
' read as a number first. True and False are those words.
Public Function Str(ByVal Value As Variant) As String
    Dim Kind As Long
    Dim Amount As Double
    Dim Whole As LongLong
    Dim Bits As LongLong
    Dim Shown As String
    Dim Negative As Boolean
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Value)
    If Kind = KindBoolean Then
        Str = Value
        Exit Function
    End If
    If Kind = KindSingle Then
        Amount = Value
        Call FloatPrimitives.TryToBits(Amount, FloatFormats.SingleBitWidth, Bits)
        Shown = Text.PlainFloating(Bits, FloatFormats.SingleBitWidth)
        Negative = Amount < 0
    ElseIf Kind = KindDouble Or Kind = KindString Then
        Amount = Value
        Call FloatPrimitives.TryToBits(Amount, FloatFormats.DoubleBitWidth, Bits)
        Shown = Text.PlainFloating(Bits, FloatFormats.DoubleBitWidth)
        Negative = Amount < 0
    ElseIf Kind = KindEmpty Then
        Shown = "0"
    Else
        Whole = Value
        Shown = Whole
        Negative = Whole < 0
    End If
    If Negative Then
        Str = Shown
    Else
        Str = " " & Shown
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Passes over the characters Val does not look at, from Index on: spaces, tabs, line feeds,
' carriage returns and the wide space. Gives the byte that stands there then, or -1 at the end.
Private Function NextCode(ByRef Bytes() As Byte, ByVal Count As Long, ByRef Index As Long) As Long
    Dim Code As Long
    Dim Passing As Boolean
    NextCode = -1
    Passing = True
    Do While Passing And Index < Count
        Code = Bytes(Index)
        Passing = False
        If Code = Space Or Code = Tabulator Or Code = LineFeed Or Code = CarriageReturn Then
            Passing = True
            Index = Index + 1
        ElseIf Code = WideSpaceFirst And Index + 2 < Count Then
            If Bytes(Index + 1) = WideSpaceRest And Bytes(Index + 2) = WideSpaceRest Then
                Passing = True
                Index = Index + 3
            End If
        End If
    Loop
    If Index < Count Then NextCode = Bytes(Index)
End Function

' The number after an ampersand, for Val: hexadecimal digits after H, octal digits after O or
' after nothing. Index is at the ampersand. The digits are a pattern of 32 bits, and what does
' not fit there is lost. A pattern of 16 bits or less is an Integer with a sign, a longer one a
' Long with a sign. An ampersand after the digits makes any pattern a Long, and a percent sign
' asks for an Integer: error 6 when the pattern has more than 16 bits.
Private Function PatternAt(ByRef Bytes() As Byte, ByVal Count As Long, ByVal Index As Long) As Double
    Dim Code As Long
    Dim Base As Long
    Dim Digit As Long
    Dim Pattern As LongLong
    Dim Reading As Boolean
    On Error GoTo Failed
    Index = Index + 1
    Code = NextCode(Bytes, Count, Index)
    Base = 8
    If Code = 72 Or Code = 104 Then
        Base = 16
        Index = Index + 1
    ElseIf Code = 79 Or Code = 111 Then
        Index = Index + 1
    End If
    Reading = True
    Do While Reading
        Code = NextCode(Bytes, Count, Index)
        Digit = -1
        If Code >= DigitZero And Code <= DigitNine Then
            Digit = Code - DigitZero
        ElseIf Code >= 65 And Code <= 70 Then
            Digit = Code - 55
        ElseIf Code >= 97 And Code <= 102 Then
            Digit = Code - 87
        End If
        If Digit < 0 Or Digit >= Base Then
            Reading = False
        Else
            Pattern = (Pattern * Base + Digit) Mod LongPatterns
            Index = Index + 1
        End If
    Loop
    If Code = Ampersand Then
        If Pattern >= LongNegative Then Pattern = Pattern - LongPatterns
    ElseIf Code = PercentSign Then
        If Pattern >= IntegerPatterns Then Err.Raise ErrorNumbers.Overflow
        If Pattern >= IntegerNegative Then Pattern = Pattern - IntegerPatterns
    ElseIf Pattern < IntegerPatterns Then
        If Pattern >= IntegerNegative Then Pattern = Pattern - IntegerPatterns
    Else
        If Pattern >= LongNegative Then Pattern = Pattern - LongPatterns
    End If
    PatternAt = Pattern
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Copies the digits that stand at Index to Plain, passing over what NextCode passes over. Gives how
' many digits there were.
Private Function CopyDigits(ByRef Bytes() As Byte, ByVal Count As Long, ByRef Index As Long, ByRef Plain() As Byte, ByRef Used As Long) As Long
    Dim Code As Long
    Dim Copied As Long
    Code = NextCode(Bytes, Count, Index)
    Do While Code >= DigitZero And Code <= DigitNine
        Plain(Used) = Code
        Used = Used + 1
        Copied = Copied + 1
        Index = Index + 1
        Code = NextCode(Bytes, Count, Index)
    Loop
    CopyDigits = Copied
End Function

' The number a text starts with, read with a full stop whatever the regional settings say: a sign,
' digits, a full stop and digits, and an exponent after E or D. Spaces, tabs and line ends are
' passed over wherever they stand. Reading stops at the first character that cannot belong to the
' number, and a text that starts with no number is 0. After an ampersand the number is read as
' PatternAt describes. Error 6 when the number is too large for a Double.
Public Function Val(ByVal Value As String) As Double
    Dim Bytes() As Byte
    Dim Plain() As Byte
    Dim Count As Long
    Dim Index As Long
    Dim Used As Long
    Dim Kept As Long
    Dim Code As Long
    Dim Digits As Long
    Dim Signed As Boolean
    Dim Bits As LongLong
    Dim Result As Double
    On Error GoTo Failed
    Call Text.ToUtf8(Value, Bytes)
    Count = BufferPrimitives.ByteStorageLength(Bytes)
    If Count = 0 Then Exit Function
    ' Plain gets the number in the one form BinaryFloat reads. It is never longer than the text
    ' and one zero.
    If Not BufferPrimitives.TryResizeBytes(Plain, Count + 1, False) Then Err.Raise ErrorNumbers.OutOfMemory
    Code = NextCode(Bytes, Count, Index)
    If Code = PlusSign Or Code = MinusSign Then
        If Code = MinusSign Then
            Plain(0) = MinusSign
            Used = 1
        End If
        Signed = True
        Index = Index + 1
        Code = NextCode(Bytes, Count, Index)
    End If
    If Code = Ampersand Then
        If Not Signed Then Val = PatternAt(Bytes, Count, Index)
        Exit Function
    End If
    Digits = CopyDigits(Bytes, Count, Index, Plain, Used)
    If Digits = 0 Then
        Plain(Used) = DigitZero
        Used = Used + 1
    End If
    Code = NextCode(Bytes, Count, Index)
    If Code = FullStop Then
        Index = Index + 1
        Kept = Used
        Plain(Used) = FullStop
        Used = Used + 1
        Code = CopyDigits(Bytes, Count, Index, Plain, Used)
        Digits = Digits + Code
        If Code = 0 Then Used = Kept
    End If
    If Digits = 0 Then Exit Function
    Code = NextCode(Bytes, Count, Index)
    If Code = 69 Or Code = LetterE Or Code = 68 Or Code = 100 Then
        ' An exponent without digits is not an exponent: the number ends before it.
        Index = Index + 1
        Kept = Used
        Plain(Used) = LetterE
        Used = Used + 1
        Code = NextCode(Bytes, Count, Index)
        If Code = PlusSign Or Code = MinusSign Then
            Plain(Used) = Code
            Used = Used + 1
            Index = Index + 1
        End If
        If CopyDigits(Bytes, Count, Index, Plain, Used) = 0 Then Used = Kept
    End If
    If Not BinaryFloat.TryParse(Plain, 0, Used, FloatFormats.DoubleBitWidth, Bits) Then Err.Raise Err.Number
    Call FloatPrimitives.TryFromBits(Bits, FloatFormats.DoubleBitWidth, Result)
    Val = Result
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A number without its fraction. Down goes to the next whole number below, so -2.5 becomes -3;
' otherwise the fraction is only taken off, so -2.5 becomes -2.
Private Function WithoutFraction(ByVal Amount As Double, ByVal Down As Boolean) As Double
    Dim Size As Double
    Dim Whole As LongLong
    Dim Result As Double
    On Error GoTo Failed
    Size = Amount
    If Size < 0 Then Size = -Size
    If Size >= WholeFrom Then
        WithoutFraction = Amount
        Exit Function
    End If
    Whole = Size
    Result = Whole
    If Result > Size Then Result = Result - 1
    If Amount < 0 Then
        If Down And Result < Size Then Result = Result + 1
        Result = -Result
    End If
    WithoutFraction = Result
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Int and Fix. The result is the kind of value that was given: a Single stays a Single and a whole
' number is given back as it is. A text is read as a Double, and a Boolean and a Variant that
' holds nothing become an Integer.
Private Function WholePart(ByVal Value As Variant, ByVal Down As Boolean) As Variant
    Dim Kind As Long
    Dim Amount As Double
    Dim Small As Single
    Dim Narrow As Integer
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Value)
    If Kind = KindSingle Then
        Amount = Value
        Small = WithoutFraction(Amount, Down)
        WholePart = Small
    ElseIf Kind = KindDouble Or Kind = KindString Then
        Amount = Value
        Amount = WithoutFraction(Amount, Down)
        WholePart = Amount
    ElseIf Kind = KindBoolean Or Kind = KindEmpty Then
        Narrow = Value
        WholePart = Narrow
    Else
        WholePart = Value
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The whole number at or below a number: Int(2.5) is 2 and Int(-2.5) is -3.
Public Function Int(ByVal Value As Variant) As Variant
    On Error GoTo Failed
    Int = WholePart(Value, True)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A number with its fraction taken off: Fix(2.5) is 2 and Fix(-2.5) is -2.
Public Function Fix(ByVal Value As Variant) As Variant
    On Error GoTo Failed
    Fix = WholePart(Value, False)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function
