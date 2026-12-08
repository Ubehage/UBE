Attribute VB_Name = "ConstantText"
' Text for the constant folder (Target-Design 6.10): the values of number, string and date
' literals; text read as a number, a Boolean or a date, and values written as text, with
' the regional settings the build read once (E10); and Like.
'
' Every function returns 0 or the number of the VB6 error it fails with, as ConstantFold
' does: 6 Overflow, 13 Type mismatch, 93 Invalid pattern string, 94 Invalid use of Null,
' or FoldNotBuilt and FoldNotConstant.
'
' Shared source: this module keeps to the profile of Target-Design 5.7 and holds no
' state. Text is converted by its own code, never by CStr, Val or CDate (5.7).
Option Explicit

Private Const ErrorOverflow As Long = 6
Private Const ErrorTypeMismatch As Long = 13
Private Const ErrorInvalidPattern As Long = 93
Private Const ErrorInvalidNull As Long = 94
Public Const ErrorInvalidObject As Long = 425

' The significant digits kept in a Currency literal's exact reading.
Private Const CurrencyDigits As Long = 36
Private Const SecondsPerDay As Long = 86400

' The parts of a date and time read from text.
Private Type DateParts
    Year As Long
    Month As Long
    Day As Long
    Seconds As Long
    HasDate As Boolean
End Type

' ---------------------------------------------------------------------------------------
' Literals
' ---------------------------------------------------------------------------------------

' The value of a number literal: Text is the token's text, Flags its flags (SourceScan:
' base, point or exponent, suffix). A whole number without a suffix is an Integer when it
' fits, else a Long, else a Double (VB6); a hex or octal number is an Integer up to 16
' bits, a Long up to 32 bits and a LongLong up to 64 bits, read as two's complement
' (&HFFFF is -1). A value too large for its suffix's kind is error 6; a suffix that does
' not fit the number (1.5%) is error 13.
Public Function FoldNumberLiteral(Text As String, ByVal Flags As Long, Result As ConstantValue) As Long
    Dim Suffix As Long
    Dim Body As String
    Suffix = Flags \ SuffixUnit
    Body = Text
    If Suffix = SuffixLongLong Then
        Body = Left$(Body, Len(Body) - 2)
    ElseIf Suffix <> SuffixNone Then
        Body = Left$(Body, Len(Body) - 1)
    End If
    If Suffix = SuffixString Then
        FoldNumberLiteral = ErrorTypeMismatch
    ElseIf (Flags And 3) <> 0 Then
        FoldNumberLiteral = BasedLiteral(Body, Flags And 3, Suffix, Result)
    ElseIf (Flags And FlagFloating) <> 0 Then
        FoldNumberLiteral = FloatingLiteral(Body, Suffix, Result)
    Else
        FoldNumberLiteral = DecimalLiteral(Body, Suffix, Result)
    End If
End Function

' A hex or octal literal (Base: NumberHex or NumberOctal).
Private Function BasedLiteral(Body As String, ByVal Base As Long, ByVal Suffix As Long, Result As ConstantValue) As Long
    Dim Digits As String
    Dim Value As Whole
    Dim Kind As ValueKind
    Dim Status As Long
    Dim Typed As ConstantValue
    Digits = Body
    ' "&17" is octal as "&O17" is (the grammar).
    If Base = NumberOctal And UCase$(Mid$(Digits, 2, 1)) <> "O" Then Digits = "&O" & Mid$(Digits, 2)
    If Not WholeFromText(Digits, Value) Then
        BasedLiteral = ErrorOverflow
        Exit Function
    End If
    Kind = BitsKind(Value)
    Select Case Suffix
    Case SuffixInteger
        If Kind <> KindInteger Then Status = ErrorOverflow
    Case SuffixLong
        If Kind = KindLongLong Then Status = ErrorOverflow Else Kind = KindLong
    Case SuffixLongLong
        Kind = KindLongLong
    End Select
    If Status <> 0 Then
        BasedLiteral = Status
        Exit Function
    End If
    Typed = WholeConstant(Kind, TwosComplement(Value, Kind))
    Select Case Suffix
    Case SuffixSingle
        Result = FloatConstant(KindSingle, WholeToSingle(Typed.Number))
    Case SuffixDouble
        Result = FloatConstant(KindDouble, WholeToDouble(Typed.Number))
    Case SuffixCurrency
        BasedLiteral = FoldConversion(Typed, KindCurrency, NoRegionalText(), Result)
    Case Else
        Result = Typed
    End Select
End Function

' The kind whose width holds the bits of a hex or octal value: Integer up to 16 bits,
' Long up to 32, LongLong beyond.
Private Function BitsKind(Value As Whole) As ValueKind
    Dim Bound As Whole
    If WholeCompare(Value, WholeFromLong(0)) >= 0 Then
        If WholeCompare(Value, WholeFromLong(65535)) <= 0 Then
            BitsKind = KindInteger
            Exit Function
        End If
        Bound = WholeShiftLeft(WholeFromLong(1), 32)
        If WholeCompare(Value, Bound) < 0 Then
            BitsKind = KindLong
            Exit Function
        End If
    End If
    BitsKind = KindLongLong
End Function

' The value of the low bits of a hex or octal value read as two's complement at the
' width of the kind.
Private Function TwosComplement(Value As Whole, ByVal Kind As ValueKind) As Whole
    Dim Adjusted As Whole
    Select Case Kind
    Case KindInteger
        If WholeCompare(Value, WholeFromLong(32767)) > 0 Then
            If WholeSubtract(Value, WholeFromLong(65536), Adjusted) Then TwosComplement = Adjusted
            Exit Function
        End If
    Case KindLong
        If WholeCompare(Value, WholeFromLong(2147483647)) > 0 Then
            If WholeSubtract(Value, WholeShiftLeft(WholeFromLong(1), 32), Adjusted) Then TwosComplement = Adjusted
            Exit Function
        End If
    End Select
    TwosComplement = Value
End Function

' A decimal literal with a point or an exponent: a Double, a Single with !, a Currency
' with @.
Private Function FloatingLiteral(Body As String, ByVal Suffix As Long, Result As ConstantValue) As Long
    Dim Bits As Whole
    Dim Status As Long
    Select Case Suffix
    Case SuffixNone, SuffixDouble
        Status = TextToDouble(Body, Bits)
        If Status = 0 Then Result = FloatConstant(KindDouble, Bits)
    Case SuffixSingle
        Status = TextToSingle(Body, Bits)
        If Status = 0 Then Result = FloatConstant(KindSingle, Bits)
    Case SuffixCurrency
        Status = CurrencyLiteral(Body, Result)
    Case Else
        Status = ErrorTypeMismatch
    End Select
    FloatingLiteral = Status
End Function

' A decimal literal of digits only.
Private Function DecimalLiteral(Body As String, ByVal Suffix As Long, Result As ConstantValue) As Long
    Dim Value As Whole
    Dim Fits As Boolean
    Dim Kind As ValueKind
    Dim Status As Long
    Fits = WholeFromText(Body, Value)
    Select Case Suffix
    Case SuffixNone
        If Fits Then
            Kind = NarrowestKind(Value, KindInteger)
            If Kind = KindByte Then Kind = KindInteger
        End If
        If Fits And Kind <> KindLongLong Then
            Result = WholeConstant(Kind, Value)
        Else
            Status = FloatingLiteral(Body, SuffixDouble, Result)
        End If
    Case SuffixInteger, SuffixLong, SuffixLongLong
        If Suffix = SuffixInteger Then Kind = KindInteger
        If Suffix = SuffixLong Then Kind = KindLong
        If Suffix = SuffixLongLong Then Kind = KindLongLong
        If Not Fits Then
            Status = ErrorOverflow
        ElseIf NarrowestKind(Value, Kind) <> Kind Then
            Status = ErrorOverflow
        Else
            Result = WholeConstant(Kind, Value)
        End If
    Case Else
        Status = FloatingLiteral(Body, Suffix, Result)
    End Select
    DecimalLiteral = Status
End Function

' A Currency literal read exactly (Body: digits, an optional point, an optional exponent),
' rounded to ten-thousandths, ties to even. Error 6 beyond Currency's range.
Private Function CurrencyLiteral(Body As String, Result As ConstantValue) As Long
    Dim Position As Long, Code As Long
    Dim Digits As Wide, Ten As Wide, Next10 As Wide, Scaled As Wide
    Dim Kept As Long, Dropped As Long, Places As Long
    Dim AfterPoint As Boolean
    Dim Exponent As Long, ExponentSign As Long
    Dim Power As Long
    Dim Value As Whole
    Ten = WideFromLongValue(10)
    Digits = WideFromLongValue(0)
    ExponentSign = 1
    For Position = 1 To Len(Body)
        Code = AscW(Mid$(Body, Position, 1))
        If Code >= 48 And Code <= 57 Then
            If Kept < CurrencyDigits Then
                If WideMultiply(Digits, Ten, Next10) Then
                    If WideAdd(Next10, WideFromLongValue(Code - 48), Digits) Then Kept = Kept + 1
                End If
                If AfterPoint Then Places = Places + 1
            ElseIf Not AfterPoint Then
                Dropped = Dropped + 1
            End If
        ElseIf Code = 46 Then
            AfterPoint = True
        Else
            ' E or D, then the exponent.
            Exponent = ExponentValue(Mid$(Body, Position + 1), ExponentSign)
            Exit For
        End If
    Next
    ' Digits * 10^Power ten-thousandths.
    Power = ExponentSign * Exponent + Dropped - Places + 4
    If Power > 38 Then
        CurrencyLiteral = ErrorOverflow
        Exit Function
    End If
    If Power >= 0 Then
        If Not WideMultiply(Digits, PowerOfTen(Power), Scaled) Then
            CurrencyLiteral = ErrorOverflow
            Exit Function
        End If
    ElseIf Power < -38 Then
        Scaled = WideFromLongValue(0)
    Else
        DivideRoundEven Digits, PowerOfTen(-Power), Scaled
    End If
    If Not WideToWhole(Scaled, Value) Then
        CurrencyLiteral = ErrorOverflow
        Exit Function
    End If
    Result = WholeConstant(KindCurrency, Value)
End Function

' The value of an exponent's text (an optional sign, then digits), capped at 9999; Sign
' is set to -1 or 1.
Private Function ExponentValue(Text As String, Sign As Long) As Long
    Dim Position As Long, Code As Long, Value As Long
    Sign = 1
    For Position = 1 To Len(Text)
        Code = AscW(Mid$(Text, Position, 1))
        If Code = 45 Then
            Sign = -1
        ElseIf Code >= 48 And Code <= 57 Then
            If Value < 9999 Then Value = Value * 10 + Code - 48
        End If
    Next
    ExponentValue = Value
End Function

' The value of a literal token, Text being its text: a number, text, a date, True, False,
' Empty or Null. Nothing is error 425 (VB6: "Invalid use of object"), which a caller where
' Nothing is a value tells apart.
Public Function LiteralTokenValue(Token As SourceToken, Text As String, Value As ConstantValue) As Long
    Select Case Token.Kind
    Case TokenNumber
        LiteralTokenValue = FoldNumberLiteral(Text, Token.Flags, Value)
    Case TokenString
        Value = StringLiteralValue(Text)
    Case TokenDate
        LiteralTokenValue = FoldDateLiteral(Text, Value)
    Case Else
        Select Case Token.Flags And (SuffixUnit - 1)
        Case KeywordTrue
            Value = BooleanConstant(True)
        Case KeywordFalse
            Value = BooleanConstant(False)
        Case KeywordEmpty
            Value = KindOnlyConstant(KindEmpty)
        Case KeywordNull
            Value = KindOnlyConstant(KindNull)
        Case Else
            LiteralTokenValue = ErrorInvalidObject
        End Select
    End Select
End Function

' The value of a string literal: the text between the quotes, "" read as one quote.
Public Function StringLiteralValue(Text As String) As ConstantValue
    Dim Inner As String
    If Len(Text) >= 2 Then Inner = Mid$(Text, 2, Len(Text) - 2)
    StringLiteralValue = TextConstant(Replace(Inner, """""", """", 1, -1, vbBinaryCompare))
End Function

' The value of a date literal (the token's text with its # signs), read month first as in
' VB6's source. Error 13 for text that is no date; FoldNotBuilt for a date without a year,
' whose value would depend on the day of the build (Target-Design 6.17).
Public Function FoldDateLiteral(Text As String, Result As ConstantValue) As Long
    Dim Parts As DateParts
    Dim Bits As Whole
    Dim Status As Long
    Status = ReadDateParts(Mid$(Text, 2, Len(Text) - 2), "MDY", Parts)
    If Status = 0 Then Status = DatePartsToBits(Parts, Bits)
    If Status = 0 Then Result = FloatConstant(KindDate, Bits)
    FoldDateLiteral = Status
End Function

' Regional settings for conversions that read no text.
Private Function NoRegionalText() As RegionalText
    NoRegionalText.DecimalSeparator = "."
End Function

' ---------------------------------------------------------------------------------------
' Text read as values
' ---------------------------------------------------------------------------------------

' Text read as the nearest Double, as VB6 reads it with the regional settings: spaces
' around it, a sign, digits with the group separator between them, the decimal separator,
' an exponent after E or D; or hex or octal after &H or &O. Error 13 for any other text,
' 6 beyond the largest Double.
Public Function TextToNumber(Text As String, Settings As RegionalText, Bits As Whole) As Long
    Dim Canonical As String
    Dim Value As Whole
    Dim Status As Long
    Status = NumberTextForm(Text, Settings, Canonical, Value)
    If Status <> 0 Then
        TextToNumber = Status
    ElseIf Len(Canonical) = 0 Then
        Bits = WholeToDouble(Value)
    Else
        TextToNumber = TextToDouble(Canonical, Bits)
    End If
End Function

' Text read as the nearest Single, rounded once (as TextToNumber).
Public Function TextToNumberAsSingle(Text As String, Settings As RegionalText, Bits As Whole) As Long
    Dim Canonical As String
    Dim Value As Whole
    Dim Status As Long
    Status = NumberTextForm(Text, Settings, Canonical, Value)
    If Status <> 0 Then
        TextToNumberAsSingle = Status
    ElseIf Len(Canonical) = 0 Then
        Bits = WholeToSingle(Value)
    Else
        TextToNumberAsSingle = TextToSingle(Canonical, Bits)
    End If
End Function

' Reads number text: Canonical gets it as SoftFloat reads it ("-12.5E3"), or stays empty
' for hex and octal text, whose value goes into Value (as a literal's, &HFFFF is -1).
Private Function NumberTextForm(Text As String, Settings As RegionalText, Canonical As String, Value As Whole) As Long
    Dim Body As String
    Dim Position As Long, Code As Long
    Dim Mantissa As TextBuilder
    Dim Exponent As String
    Dim Sign As String, Character As String
    Dim HasDigit As Boolean, AfterPoint As Boolean, LastWasDigit As Boolean
    Dim DecimalSign As String, GroupSign As String
    Dim Parsed As ConstantValue
    Body = TrimSpaces(Text)
    NumberTextForm = ErrorTypeMismatch
    If Len(Body) = 0 Then Exit Function
    If Left$(Body, 1) = "&" Then
        Select Case UCase$(Mid$(Body, 2, 1))
        Case "H"
            If FoldNumberLiteral(Body, NumberHex, Parsed) <> 0 Then Exit Function
        Case "O"
            If FoldNumberLiteral(Body, NumberOctal, Parsed) <> 0 Then Exit Function
        Case Else
            Exit Function
        End Select
        Value = Parsed.Number
        Canonical = ""
        NumberTextForm = 0
        Exit Function
    End If
    DecimalSign = Settings.DecimalSeparator
    If Len(DecimalSign) = 0 Then DecimalSign = "."
    GroupSign = Settings.GroupSeparator
    Position = 1
    Character = Mid$(Body, 1, 1)
    If Character = "+" Or Character = "-" Then
        If Character = "-" Then Sign = "-"
        Position = 2
    End If
    Do While Position <= Len(Body)
        Character = Mid$(Body, Position, 1)
        Code = AscW(Character)
        If Code >= 48 And Code <= 57 Then
            AppendText Mantissa, Character
            HasDigit = True
            LastWasDigit = True
            Position = Position + 1
        ElseIf Mid$(Body, Position, Len(DecimalSign)) = DecimalSign And Not AfterPoint Then
            AppendText Mantissa, "."
            AfterPoint = True
            LastWasDigit = False
            Position = Position + Len(DecimalSign)
        ElseIf Len(GroupSign) > 0 And Mid$(Body, Position, Len(GroupSign)) = GroupSign And Not AfterPoint And LastWasDigit Then
            Position = Position + Len(GroupSign)
        Else
            Exit Do
        End If
    Loop
    If Not HasDigit Then Exit Function
    If Position <= Len(Body) Then
        Select Case UCase$(Mid$(Body, Position, 1))
        Case "E", "D"
            Exponent = Mid$(Body, Position + 1)
            If Not IsExponentText(Exponent) Then Exit Function
            AppendText Mantissa, "E" & Exponent
        Case Else
            Exit Function
        End Select
    End If
    Canonical = Sign & BuiltText(Mantissa)
    NumberTextForm = 0
End Function

' Tells whether text is an exponent: an optional sign, then at least one digit.
Private Function IsExponentText(Text As String) As Boolean
    Dim Position As Long, Code As Long
    Position = 1
    If Left$(Text, 1) = "+" Or Left$(Text, 1) = "-" Then Position = 2
    If Position > Len(Text) Then Exit Function
    Do While Position <= Len(Text)
        Code = AscW(Mid$(Text, Position, 1))
        If Code < 48 Or Code > 57 Then Exit Function
        Position = Position + 1
    Loop
    IsExponentText = True
End Function

' Text without spaces and tabs around it.
Private Function TrimSpaces(Text As String) As String
    Dim First As Long, Last As Long
    First = 1
    Last = Len(Text)
    Do While First <= Last
        If Mid$(Text, First, 1) <> " " And Mid$(Text, First, 1) <> vbTab Then Exit Do
        First = First + 1
    Loop
    Do While Last >= First
        If Mid$(Text, Last, 1) <> " " And Mid$(Text, Last, 1) <> vbTab Then Exit Do
        Last = Last - 1
    Loop
    If Last >= First Then TrimSpaces = Mid$(Text, First, Last - First + 1)
End Function

' Text read as a Boolean: True or False in any case (CStr's words, measured: CBool("True")
' is True on a Danish machine), or a number, which is True when it is not 0.
Public Function TextToBoolean(Text As String, Settings As RegionalText, Result As Boolean) As Long
    Dim Body As String
    Dim Bits As Whole
    Dim Status As Long
    Body = LCase$(TrimSpaces(Text))
    If Body = "true" Then
        Result = True
    ElseIf Body = "false" Then
        Result = False
    Else
        Status = TextToNumber(Text, Settings, Bits)
        If Status = 0 Then Result = (DoubleCompare(Bits, WholeFromLong(0)) <> FloatEqual)
    End If
    TextToBoolean = Status
End Function

' Text read as a Date: a number is the date it stands for; other text is read as a date,
' its numbers in the order of the regional short date format.
Public Function TextToDate(Text As String, Settings As RegionalText, Bits As Whole) As Long
    Dim Number As Whole
    Dim Parts As DateParts
    Dim Status As Long
    If TextToNumber(Text, Settings, Number) = 0 Then
        TextToDate = DoubleToDate(Number, Bits)
        Exit Function
    End If
    Status = ReadDateParts(Text, DateOrder(Settings.ShortDateFormat), Parts)
    If Status = 0 Then Status = DatePartsToBits(Parts, Bits)
    TextToDate = Status
End Function

' The order of day, month and year in a date format ("dd-MM-yyyy" gives "DMY").
Private Function DateOrder(Picture As String) As String
    Dim Position As Long
    Dim Letter As String
    Dim Order As TextBuilder
    For Position = 1 To Len(Picture)
        Letter = UCase$(Mid$(Picture, Position, 1))
        If (Letter = "D" Or Letter = "M" Or Letter = "Y") And InStr(1, BuiltText(Order), Letter, vbBinaryCompare) = 0 Then
            AppendText Order, Letter
        End If
    Next
    DateOrder = BuiltText(Order)
    If Len(DateOrder) <> 3 Then DateOrder = "MDY"
End Function

' ---------------------------------------------------------------------------------------
' Dates
' ---------------------------------------------------------------------------------------

' Reads a date and a time from text: numbers and English month names separated by / - .
' , and spaces, then a time h:mm or h:mm:ss with an optional AM, PM, A or P. Three
' numbers are a date in Order ("MDY"), or year first when the first has three or more
' digits or is above 31; a month that cannot be one is swapped with the day. A time alone
' is on the date 0. Error 13 for text that is no date; FoldNotBuilt for a date without a
' year.
Private Function ReadDateParts(Text As String, Order As String, Parts As DateParts) As Long
    Dim Numbers(0 To 2) As Long, Widths(0 To 2) As Long
    Dim Times(0 To 2) As Long
    Dim NumberCount As Long, TimeCount As Long
    Dim MonthName As Long
    Dim Position As Long, Start As Long, Code As Long
    Dim Value As Long
    Dim Word As String
    Dim InTime As Boolean, Meridian As Long
    ReadDateParts = ErrorTypeMismatch
    Position = 1
    Do While Position <= Len(Text)
        Code = AscW(Mid$(Text, Position, 1))
        If Code >= 48 And Code <= 57 Then
            Start = Position
            Value = 0
            Do While Position <= Len(Text)
                Code = AscW(Mid$(Text, Position, 1))
                If Code < 48 Or Code > 57 Then Exit Do
                If Value > 99999 Then Exit Function
                Value = Value * 10 + Code - 48
                Position = Position + 1
            Loop
            If Position <= Len(Text) Then
                If Mid$(Text, Position, 1) = ":" Then InTime = True
            End If
            If InTime Then
                If TimeCount > 2 Then Exit Function
                Times(TimeCount) = Value
                TimeCount = TimeCount + 1
                If Position <= Len(Text) Then
                    If Mid$(Text, Position, 1) <> ":" Then InTime = False
                Else
                    InTime = False
                End If
            Else
                If NumberCount > 2 Then Exit Function
                Numbers(NumberCount) = Value
                Widths(NumberCount) = Position - Start
                NumberCount = NumberCount + 1
            End If
        ElseIf (Code >= 65 And Code <= 90) Or (Code >= 97 And Code <= 122) Then
            Start = Position
            Do While Position <= Len(Text)
                Code = AscW(Mid$(Text, Position, 1))
                If Not ((Code >= 65 And Code <= 90) Or (Code >= 97 And Code <= 122)) Then Exit Do
                Position = Position + 1
            Loop
            Word = LCase$(Mid$(Text, Start, Position - Start))
            Select Case Word
            Case "am", "a"
                If TimeCount = 0 Or Meridian <> 0 Then Exit Function
                Meridian = 1
            Case "pm", "p"
                If TimeCount = 0 Or Meridian <> 0 Then Exit Function
                Meridian = 2
            Case Else
                If MonthName <> 0 Then Exit Function
                MonthName = MonthNumber(Word)
                If MonthName = 0 Then Exit Function
            End Select
        ElseIf Code = 47 Or Code = 45 Or Code = 46 Or Code = 44 Or Code = 32 Or Code = 9 Or Code = 58 Then
            Position = Position + 1
        Else
            Exit Function
        End If
    Loop
    If TimeCount = 1 Then Exit Function
    If TimeCount > 0 Then
        If Not TimeSeconds(Times, TimeCount, Meridian, Parts.Seconds) Then Exit Function
    ElseIf Meridian <> 0 Then
        Exit Function
    End If
    If MonthName <> 0 Then
        ReadDateParts = NamedMonthDate(Numbers, Widths, NumberCount, MonthName, Parts)
        Exit Function
    End If
    If NumberCount = 0 Then
        If TimeCount = 0 Then Exit Function
        Parts.HasDate = False
        ReadDateParts = 0
        Exit Function
    End If
    If NumberCount < 3 Then
        ReadDateParts = FoldNotBuilt
        Exit Function
    End If
    ReadDateParts = NumberedDate(Numbers, Widths, Order, Parts)
End Function

' The seconds of a time h:mm or h:mm:ss with AM (1) or PM (2) or neither (0).
Private Function TimeSeconds(Times() As Long, ByVal Count As Long, ByVal Meridian As Long, Seconds As Long) As Boolean
    Dim Hours As Long
    Hours = Times(0)
    If Meridian <> 0 Then
        If Hours < 1 Or Hours > 12 Then Exit Function
        If Hours = 12 Then Hours = 0
        If Meridian = 2 Then Hours = Hours + 12
    End If
    If Hours > 23 Or Times(1) > 59 Then Exit Function
    If Count = 3 Then
        If Times(2) > 59 Then Exit Function
    Else
        Times(2) = 0
    End If
    Seconds = Hours * 3600 + Times(1) * 60 + Times(2)
    TimeSeconds = True
End Function

' The number of an English month name or its first three letters, or 0.
Private Function MonthNumber(Word As String) As Long
    Dim Names() As String
    Dim Index As Long
    Names = Split("january february march april may june july august september october november december", " ")
    For Index = 0 To 11
        If Word = Names(Index) Or Word = Left$(Names(Index), 3) Then
            MonthNumber = Index + 1
            Exit Function
        End If
    Next
End Function

' A date written with a month name: the day, then the year ("Jan 1, 2000", "1 Jan 2000").
Private Function NamedMonthDate(Numbers() As Long, Widths() As Long, ByVal Count As Long, ByVal Month As Long, Parts As DateParts) As Long
    If Count <> 2 Then
        If Count < 2 Then NamedMonthDate = FoldNotBuilt Else NamedMonthDate = ErrorTypeMismatch
        Exit Function
    End If
    Parts.Day = Numbers(0)
    Parts.Month = Month
    Parts.Year = FullYear(Numbers(1), Widths(1))
    Parts.HasDate = True
    If Not ValidDate(Parts) Then NamedMonthDate = ErrorTypeMismatch
End Function

' A date of three numbers in the given order, or year first when the first number has
' three or more digits or is above 31; a month above 12 is swapped with a day that can
' be a month.
Private Function NumberedDate(Numbers() As Long, Widths() As Long, Order As String, Parts As DateParts) As Long
    Dim Index As Long
    Dim Swap As Long
    If Widths(0) >= 3 Or Numbers(0) > 31 Then
        Parts.Year = FullYear(Numbers(0), Widths(0))
        Parts.Month = Numbers(1)
        Parts.Day = Numbers(2)
    Else
        For Index = 0 To 2
            Select Case Mid$(Order, Index + 1, 1)
            Case "D"
                Parts.Day = Numbers(Index)
            Case "M"
                Parts.Month = Numbers(Index)
            Case Else
                Parts.Year = FullYear(Numbers(Index), Widths(Index))
            End Select
        Next
    End If
    If Parts.Month > 12 And Parts.Day <= 12 Then
        Swap = Parts.Month
        Parts.Month = Parts.Day
        Parts.Day = Swap
    End If
    Parts.HasDate = True
    If Not ValidDate(Parts) Then NumberedDate = ErrorTypeMismatch
End Function

' A year written with one or two digits is in 1930 to 2029 (VB6's window).
Private Function FullYear(ByVal Year As Long, ByVal Size As Long) As Long
    If Size <= 2 Then
        If Year < 30 Then Year = Year + 2000 Else Year = Year + 1900
    End If
    FullYear = Year
End Function

' Tells whether a date lies in VB6's range of years 100 to 9999 and its day exists.
Private Function ValidDate(Parts As DateParts) As Boolean
    If Parts.Year < 100 Or Parts.Year > 9999 Then Exit Function
    If Parts.Month < 1 Or Parts.Month > 12 Then Exit Function
    If Parts.Day < 1 Or Parts.Day > DaysInMonth(Parts.Year, Parts.Month) Then Exit Function
    ValidDate = True
End Function

' The number of days of a month.
Private Function DaysInMonth(ByVal Year As Long, ByVal Month As Long) As Long
    Select Case Month
    Case 4, 6, 9, 11
        DaysInMonth = 30
    Case 2
        If (Year Mod 4 = 0 And Year Mod 100 <> 0) Or Year Mod 400 = 0 Then DaysInMonth = 29 Else DaysInMonth = 28
    Case Else
        DaysInMonth = 31
    End Select
End Function

' The days from 1 March of year 0 of the proleptic Gregorian calendar to a date, less
' 719468 (the civil-days algorithm); the difference of two of them is a count of days.
Private Function CivilDays(ByVal Year As Long, ByVal Month As Long, ByVal Day As Long) As Long
    Dim Era As Long, YearOfEra As Long, DayOfYear As Long, DayOfEra As Long
    If Month <= 2 Then Year = Year - 1
    Era = Year \ 400
    YearOfEra = Year - Era * 400
    If Month > 2 Then
        DayOfYear = (153 * (Month - 3) + 2) \ 5 + Day - 1
    Else
        DayOfYear = (153 * (Month + 9) + 2) \ 5 + Day - 1
    End If
    DayOfEra = YearOfEra * 365 + YearOfEra \ 4 - YearOfEra \ 100 + DayOfYear
    CivilDays = Era * 146097 + DayOfEra - 719468
End Function

' The date of a count of days from CivilDays' origin (the inverse of CivilDays).
Private Sub CivilDate(ByVal Days As Long, Parts As DateParts)
    Dim Era As Long, DayOfEra As Long, YearOfEra As Long, DayOfYear As Long, MonthIndex As Long
    Days = Days + 719468
    Era = Days \ 146097
    DayOfEra = Days - Era * 146097
    YearOfEra = (DayOfEra - DayOfEra \ 1460 + DayOfEra \ 36524 - DayOfEra \ 146096) \ 365
    DayOfYear = DayOfEra - (365 * YearOfEra + YearOfEra \ 4 - YearOfEra \ 100)
    MonthIndex = (5 * DayOfYear + 2) \ 153
    Parts.Day = DayOfYear - (153 * MonthIndex + 2) \ 5 + 1
    If MonthIndex < 10 Then Parts.Month = MonthIndex + 3 Else Parts.Month = MonthIndex - 9
    Parts.Year = YearOfEra + Era * 400
    If Parts.Month <= 2 Then Parts.Year = Parts.Year + 1
End Sub

' A date and time as a Date's IEEE bits: the days from 30 December 1899, the time as the
' fraction of a day, which for a date before that day is counted away from 0 (VB6's form:
' -1.25 is 29 December 1899 at 6:00).
Private Function DatePartsToBits(Parts As DateParts, Bits As Whole) As Long
    Dim Days As Long
    Dim Total As Whole, DayCount As Whole
    Dim Status As Long
    If Parts.HasDate Then Days = CivilDays(Parts.Year, Parts.Month, Parts.Day) - CivilDays(1899, 12, 30)
    If Not WholeMultiply(WholeFromLong(Days), WholeFromLong(SecondsPerDay), DayCount) Then
        DatePartsToBits = ErrorOverflow
        Exit Function
    End If
    If Days < 0 Then
        Status = BooleanFailure(WholeSubtract(DayCount, WholeFromLong(Parts.Seconds), Total))
    Else
        Status = BooleanFailure(WholeAdd(DayCount, WholeFromLong(Parts.Seconds), Total))
    End If
    If Status = 0 Then Status = DoubleDivide(WholeToDouble(Total), WholeToDouble(WholeFromLong(SecondsPerDay)), Bits)
    DatePartsToBits = Status
End Function

' A Date's IEEE bits as a date and the seconds of its time, rounded to the second.
Private Function BitsToDateParts(Bits As Whole, Parts As DateParts) As Long
    Dim Magnitude As Whole, Product As Whole, Seconds As Whole, Days As Whole, Rest As Whole
    Dim Status As Long
    Dim DayCount As Long
    Dim Negative As Boolean
    Negative = (DoubleCompare(Bits, WholeFromLong(0)) = FloatLess)
    If Negative Then Magnitude = DoubleNegate(Bits) Else Magnitude = Bits
    Status = DoubleMultiply(Magnitude, WholeToDouble(WholeFromLong(SecondsPerDay)), Product)
    If Status = 0 Then Status = DoubleToWhole(Product, Seconds)
    If Status = 0 Then
        If Not WholeDivide(Seconds, WholeFromLong(SecondsPerDay), Days) Then Status = ErrorOverflow
    End If
    If Status = 0 Then
        If Not WholeModulo(Seconds, WholeFromLong(SecondsPerDay), Rest) Then Status = ErrorOverflow
    End If
    If Status = 0 Then
        If Not WholeToLong(Days, DayCount) Then Status = ErrorOverflow
    End If
    If Status = 0 Then
        If Not WholeToLong(Rest, Parts.Seconds) Then Status = ErrorOverflow
    End If
    If Status <> 0 Then
        BitsToDateParts = Status
        Exit Function
    End If
    If Negative Then DayCount = -DayCount
    Parts.HasDate = (DayCount <> 0)
    CivilDate DayCount + CivilDays(1899, 12, 30), Parts
End Function

' 0 when True, else error 6.
Private Function BooleanFailure(ByVal Fits As Boolean) As Long
    If Not Fits Then BooleanFailure = ErrorOverflow
End Function

' ---------------------------------------------------------------------------------------
' Values written as text
' ---------------------------------------------------------------------------------------

' A value as CStr writes it with the regional settings: True and False in English (CStr's
' words, measured), numbers with the regional decimal separator and 15 significant digits
' for a Double (7 for a Single), a date in the short date format and the time format.
' Error 94 for Null.
Public Function ValueToText(Value As ConstantValue, Settings As RegionalText, Text As String) As Long
    Dim DecimalSign As String
    DecimalSign = Settings.DecimalSeparator
    If Len(DecimalSign) = 0 Then DecimalSign = "."
    Select Case Value.Kind
    Case KindString
        Text = Value.Text
    Case KindEmpty
        Text = ""
    Case KindBoolean
        If WholeCompare(Value.Number, WholeFromLong(0)) <> 0 Then Text = "True" Else Text = "False"
    Case KindByte, KindInteger, KindLong, KindLongLong, KindLongPtr
        If Value.Beyond64 Then
            Text = DoubleToText(WholePairToDouble(Value.WideNumber.High, Value.WideNumber.Low), 15, DecimalSign)
        Else
            Text = WholeToText(Value.Number)
        End If
    Case KindSingle
        Text = SingleToText(Value.Number, 7, DecimalSign)
    Case KindDouble
        Text = DoubleToText(Value.Number, 15, DecimalSign)
    Case KindCurrency
        Text = ScaledText(WideFromWhole(Value.Number), 4, DecimalSign)
    Case KindDecimal
        Text = ScaledText(DecimalWide(Value.DecimalNumber), Value.DecimalNumber.Places, DecimalSign)
    Case KindDate
        ValueToText = DateText(Value.Number, Settings, Text)
    Case KindNull
        ValueToText = ErrorInvalidNull
    Case Else
        ValueToText = FoldNotConstant
    End Select
End Function

' A Decimal's signed whole number of 10^-Places as 128 bits.
Private Function DecimalWide(Value As DecimalValue) As Wide
    Dim Magnitude As Wide, Negated As Wide
    Magnitude.High = Value.High
    Magnitude.Low = Value.Low
    If Value.Negative Then
        If WideNegate(Magnitude, Negated) Then Magnitude = Negated
    End If
    DecimalWide = Magnitude
End Function

' A whole number of 10^-Places as decimal text, without trailing zeros after the
' separator.
Private Function ScaledText(Scaled As Wide, ByVal Places As Long, DecimalSign As String) As String
    Dim Digits As String, WholePart As String, Fraction As String
    Dim Negative As Boolean
    Dim Last As Long
    Digits = WideDigits(Scaled, Negative)
    If Len(Digits) <= Places Then Digits = String$(Places - Len(Digits) + 1, "0") & Digits
    WholePart = Left$(Digits, Len(Digits) - Places)
    Fraction = Right$(Digits, Places)
    Last = Len(Fraction)
    Do While Last > 0
        If Mid$(Fraction, Last, 1) <> "0" Then Exit Do
        Last = Last - 1
    Loop
    Fraction = Left$(Fraction, Last)
    If Negative Then WholePart = "-" & WholePart
    If Len(Fraction) > 0 Then ScaledText = WholePart & DecimalSign & Fraction Else ScaledText = WholePart
End Function

' The decimal digits of a 128-bit whole number's magnitude; Negative tells its sign.
Private Function WideDigits(Value As Wide, Negative As Boolean) As String
    Dim Rest As Wide, Quotient As Wide, Digit As Wide
    Dim Ten As Wide
    Dim Digits As String
    Dim Number As Whole
    Dim Count As Long
    Ten = WideFromLongValue(10)
    Rest = Value
    Negative = (WideCompare(Rest, WideFromLongValue(0)) < 0)
    ' Digits are taken from the signed value, so -2^127 needs no negation.
    Digits = String$(40, "0")
    Count = 0
    Do
        If Not WideModulo(Rest, Ten, Digit) Then Exit Do
        If Not WideDivide(Rest, Ten, Quotient) Then Exit Do
        If WideToWhole(Digit, Number) Then
            Count = Count + 1
            Mid$(Digits, 41 - Count, 1) = Mid$("0123456789", Abs(WholeDigit(Number)) + 1, 1)
        End If
        Rest = Quotient
    Loop While WideCompare(Rest, WideFromLongValue(0)) <> 0
    If Count = 0 Then Count = 1
    WideDigits = Right$(Digits, Count)
End Function

' A digit's value from a Whole of -9 to 9.
Private Function WholeDigit(Value As Whole) As Long
    Dim Digit As Long
    If WholeToLong(Value, Digit) Then WholeDigit = Digit
End Function

' A Date as CStr writes it: the date in the short date format, the time in the time
' format; only the time on the date 0, only the date when the time is 0.
Private Function DateText(Bits As Whole, Settings As RegionalText, Text As String) As Long
    Dim Parts As DateParts
    Dim Status As Long
    Dim DatePart As String, TimePart As String
    Status = BitsToDateParts(Bits, Parts)
    If Status = 0 Then
        If Parts.HasDate Then Status = FormatDateParts(Parts, Settings.ShortDateFormat, "M/d/yyyy", DatePart)
    End If
    If Status = 0 Then
        If Not Parts.HasDate Or Parts.Seconds <> 0 Then Status = FormatDateParts(Parts, Settings.TimeFormat, "h:mm:ss tt", TimePart)
    End If
    If Status <> 0 Then
        DateText = Status
        Exit Function
    End If
    If Len(DatePart) > 0 And Len(TimePart) > 0 Then
        Text = DatePart & " " & TimePart
    Else
        Text = DatePart & TimePart
    End If
End Function

' Writes a date and time by a Windows format picture: d, dd, M, MM, y, yy, yyyy, h, hh,
' H, HH, m, mm, s, ss, t, tt and text in single quotes. Day and month names are not
' known to the folder (FoldNotBuilt); AM and PM are written in English.
Private Function FormatDateParts(Parts As DateParts, Picture As String, Fallback As String, Text As String) As Long
    Dim Layout As String, Letter As String
    Dim Out As TextBuilder
    Dim Position As Long, RunEnd As Long, Count As Long, Hours As Long
    Layout = Picture
    If Len(Layout) = 0 Then Layout = Fallback
    Position = 1
    Do While Position <= Len(Layout)
        Letter = Mid$(Layout, Position, 1)
        If Letter = "'" Then
            RunEnd = InStr(Position + 1, Layout, "'", vbBinaryCompare)
            If RunEnd = 0 Then RunEnd = Len(Layout) + 1
            AppendText Out, Mid$(Layout, Position + 1, RunEnd - Position - 1)
            Position = RunEnd + 1
        Else
            RunEnd = Position
            Do While RunEnd < Len(Layout)
                If Mid$(Layout, RunEnd + 1, 1) <> Letter Then Exit Do
                RunEnd = RunEnd + 1
            Loop
            Count = RunEnd - Position + 1
            Select Case Letter
            Case "d"
                If Count > 2 Then
                    FormatDateParts = FoldNotBuilt
                    Exit Function
                End If
                AppendText Out, Padded(Parts.Day, Count)
            Case "M"
                If Count > 2 Then
                    FormatDateParts = FoldNotBuilt
                    Exit Function
                End If
                AppendText Out, Padded(Parts.Month, Count)
            Case "y"
                If Count <= 2 Then AppendText Out, Padded(Parts.Year Mod 100, Count) Else AppendText Out, Padded(Parts.Year, 4)
            Case "h"
                Hours = (Parts.Seconds \ 3600) Mod 12
                If Hours = 0 Then Hours = 12
                AppendText Out, Padded(Hours, Count)
            Case "H"
                AppendText Out, Padded(Parts.Seconds \ 3600, Count)
            Case "m"
                AppendText Out, Padded((Parts.Seconds \ 60) Mod 60, Count)
            Case "s"
                AppendText Out, Padded(Parts.Seconds Mod 60, Count)
            Case "t"
                If Parts.Seconds >= 43200 Then AppendText Out, Left$("PM", Count) Else AppendText Out, Left$("AM", Count)
            Case "g"
                ' The era is left out.
            Case Else
                AppendText Out, Mid$(Layout, Position, Count)
            End Select
            Position = RunEnd + 1
        End If
    Loop
    Text = BuiltText(Out)
End Function

' A number with at least Size digits.
Private Function Padded(ByVal Value As Long, ByVal Size As Long) As String
    Dim Digits As String
    Digits = LongText(Value)
    If Len(Digits) < Size Then Digits = String$(Size - Len(Digits), "0") & Digits
    Padded = Digits
End Function

' A Long's decimal digits.
Private Function LongText(ByVal Value As Long) As String
    LongText = WholeToText(WholeFromLong(Value))
End Function

' ---------------------------------------------------------------------------------------
' Like
' ---------------------------------------------------------------------------------------

' Like by character codes (Option Compare Binary): ? is one character, * any run, # one
' digit, [list] and [!list] one character in or not in the list, with ranges a-z; [] is
' nothing. Error 93 for a [ without ] and a range whose end comes before its start.
Public Function LikeMatches(Text As String, Pattern As String, Result As Boolean) As Long
    Dim TextAt As Long, PatternAt As Long
    Dim StarAt As Long, StarText As Long
    Dim Size As Long
    Dim Matches As Boolean
    Dim Status As Long
    Status = CheckPattern(Pattern)
    If Status <> 0 Then
        LikeMatches = Status
        Exit Function
    End If
    TextAt = 1
    PatternAt = 1
    Do
        ' Empty lists match nothing and take no character.
        Do While Mid$(Pattern, PatternAt, 2) = "[]"
            PatternAt = PatternAt + 2
        Loop
        If TextAt > Len(Text) Then Exit Do
        If Mid$(Pattern, PatternAt, 1) = "*" Then
            StarAt = PatternAt
            StarText = TextAt
            PatternAt = PatternAt + 1
        Else
            Matches = False
            If PatternAt <= Len(Pattern) Then Matches = ElementMatches(Pattern, PatternAt, AscW(Mid$(Text, TextAt, 1)), Size)
            If Matches Then
                TextAt = TextAt + 1
                PatternAt = PatternAt + Size
            ElseIf StarAt > 0 Then
                StarText = StarText + 1
                TextAt = StarText
                PatternAt = StarAt + 1
            Else
                Exit Do
            End If
        End If
    Loop
    If TextAt <= Len(Text) Then
        Result = False
        Exit Function
    End If
    Do While PatternAt <= Len(Pattern)
        If Mid$(Pattern, PatternAt, 1) = "*" Then
            PatternAt = PatternAt + 1
        ElseIf Mid$(Pattern, PatternAt, 2) = "[]" Then
            PatternAt = PatternAt + 2
        Else
            Exit Do
        End If
    Loop
    Result = (PatternAt > Len(Pattern))
End Function

' Error 93 when a pattern has a [ without ] or a range whose end comes before its start.
Private Function CheckPattern(Pattern As String) As Long
    Dim Position As Long, Closing As Long, Index As Long
    Position = InStr(1, Pattern, "[", vbBinaryCompare)
    Do While Position > 0
        Closing = InStr(Position + 1, Pattern, "]", vbBinaryCompare)
        If Closing = 0 Then
            CheckPattern = ErrorInvalidPattern
            Exit Function
        End If
        For Index = Position + 1 To Closing - 1
            If Mid$(Pattern, Index, 1) = "-" And Index > Position + 1 And Index < Closing - 1 Then
                If Not (Index = Position + 2 And Mid$(Pattern, Position + 1, 1) = "!") Then
                    If AscW(Mid$(Pattern, Index + 1, 1)) < AscW(Mid$(Pattern, Index - 1, 1)) Then
                        CheckPattern = ErrorInvalidPattern
                        Exit Function
                    End If
                End If
            End If
        Next
        Position = InStr(Closing + 1, Pattern, "[", vbBinaryCompare)
    Loop
End Function

' Tells whether the pattern element at Position matches one character; Size is the
' element's length in the pattern.
Private Function ElementMatches(Pattern As String, ByVal Position As Long, ByVal Code As Long, Size As Long) As Boolean
    Dim Closing As Long, Index As Long, First As Long
    Dim Negated As Boolean, Found As Boolean
    Select Case Mid$(Pattern, Position, 1)
    Case "?"
        Size = 1
        ElementMatches = True
    Case "#"
        Size = 1
        ElementMatches = (Code >= 48 And Code <= 57)
    Case "["
        Closing = InStr(Position + 1, Pattern, "]", vbBinaryCompare)
        Size = Closing - Position + 1
        First = Position + 1
        If Mid$(Pattern, First, 1) = "!" And First < Closing Then
            Negated = True
            First = First + 1
        End If
        Index = First
        Do While Index < Closing
            If Index + 2 < Closing And Mid$(Pattern, Index + 1, 1) = "-" Then
                If Code >= AscW(Mid$(Pattern, Index, 1)) And Code <= AscW(Mid$(Pattern, Index + 2, 1)) Then Found = True
                Index = Index + 3
            Else
                If Code = AscW(Mid$(Pattern, Index, 1)) Then Found = True
                Index = Index + 1
            End If
        Loop
        ElementMatches = (Found <> Negated)
    Case Else
        Size = 1
        ElementMatches = (Code = AscW(Mid$(Pattern, Position, 1)))
    End Select
End Function
