Attribute VB_Name = "ConstantFold"
' The constant folder (Target-Design 6.10): works out operators and conversions on
' constant values when the program is built, exactly as the finished program would.
'
' OperatorRules decides for each operation the kind of the result, the kind the operands
' are converted to, the method and what an overflow does (6.9); this module carries the
' method out on ConstantValue records. Single and Double values are IEEE bits worked on
' by SoftFloat, whole numbers Wholes, and a whole-number intermediate beyond 64 bits is
' carried exactly in 128 bits (WideArithmetic; language-spec 3.10, 3.11).
'
' Every procedure returns 0 or the number of the VB6 error the operation fails with (6
' Overflow, 11 Division by zero, 13 Type mismatch, 5 Invalid procedure call or argument,
' 94 Invalid use of Null, 93 Invalid pattern string). In a declaration the caller reports
' it as a build error, in a statement it does not fold (6.10). FoldNotBuilt and
' FoldNotConstant say that the folder cannot give the value; Result is then unchanged.
'
' Text conversions use the regional settings the build read once (HostText.
' RegionalSettings; 6.10, E10).
'
' Shared source: this module keeps to the profile of Target-Design 5.7 and holds no
' state.
Option Explicit

' A constant value.
Public Type ConstantValue
    Kind As ValueKind
    ' A whole number (Boolean: 0 or -1), a Currency's ten-thousandths, or the IEEE bits of
    ' a Single, Double or Date.
    Number As Whole
    ' A whole-number result beyond 64 bits: WideNumber holds it, and Kind is LongLong.
    Beyond64 As Boolean
    WideNumber As Wide
    ' A Double that stands for a whole-number intermediate beyond 128 bits: given to a
    ' whole-number kind it is error 6 (language-spec 3.11, "What still fails").
    FromBeyond128 As Boolean
    DecimalNumber As DecimalValue
    Text As String
    ' The value is held as in a Variant: a #Const name or a constant the project
    ' or the compiler supplies, and a result worked out with one (6.3; probe
    ' directives: UNDEF = "0" is True, "5" = 5 too).
    InVariant As Boolean
End Type

' The folder cannot work this value out yet; the caller reports it as not built yet.
Public Const FoldNotBuilt As Long = -1
' The value is known only when the program runs (an object, a declared Variant).
Public Const FoldNotConstant As Long = -2

Private Const ErrorInvalidCall As Long = 5
Private Const ErrorOverflow As Long = 6
Private Const ErrorDivisionByZero As Long = 11
Private Const ErrorTypeMismatch As Long = 13

' ---------------------------------------------------------------------------------------
' Values
' ---------------------------------------------------------------------------------------

' A whole-number value of the given kind.
Public Function WholeConstant(ByVal Kind As ValueKind, Value As Whole) As ConstantValue
    WholeConstant.Kind = Kind
    WholeConstant.Number = Value
End Function

' A Boolean value.
Public Function BooleanConstant(ByVal Value As Boolean) As ConstantValue
    BooleanConstant.Kind = KindBoolean
    If Value Then
        BooleanConstant.Number = WholeFromLong(-1)
    Else
        BooleanConstant.Number = WholeFromLong(0)
    End If
End Function

' A value of a kind held in IEEE bits: Single, Double or Date.
Public Function FloatConstant(ByVal Kind As ValueKind, Bits As Whole) As ConstantValue
    FloatConstant.Kind = Kind
    FloatConstant.Number = Bits
End Function

' A text value.
Public Function TextConstant(Text As String) As ConstantValue
    TextConstant.Kind = KindString
    TextConstant.Text = Text
End Function

' A value of a kind that has no value of its own: Empty or Null.
Public Function KindOnlyConstant(ByVal Kind As ValueKind) As ConstantValue
    KindOnlyConstant.Kind = Kind
    KindOnlyConstant.Number = WholeFromLong(0)
End Function

' The final value of a Const without a type (language-spec 3.10): a whole number beyond
' 64 bits becomes the nearest Double.
Public Sub FinishUntypedConstant(Value As ConstantValue)
    If Value.Beyond64 Then
        Value.Number = WholePairToDouble(Value.WideNumber.High, Value.WideNumber.Low)
        Value.Kind = KindDouble
        Value.Beyond64 = False
    End If
End Sub

' ---------------------------------------------------------------------------------------
' Operators
' ---------------------------------------------------------------------------------------

' Works out an operator on constant values. Not and the minus sign take Right only (Left
' is ignored). Form is where an operand comes from (FormConstant in a declaration or a
' statement); an operand held as in a Variant (InVariant) is FormInVariant, and so is
' the result of an operation on one. Mode is the module's Option Compare.
Public Function FoldOperator(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        ByVal Form As OperandForm, ByVal Mode As CompareMode, Settings As RegionalText, Result As ConstantValue) As Long
    Dim Answer As OperatorAnswer
    Dim LeftKind As ValueKind
    Dim LeftForm As OperandForm, RightForm As OperandForm
    Dim Value As ConstantValue
    Dim Status As Long
    LeftForm = Form
    RightForm = Form
    If Right.InVariant Then RightForm = FormInVariant
    If Operation = OperatorNot Or Operation = OperatorNegate Then
        LeftKind = KindNone
    Else
        LeftKind = Left.Kind
        If Left.InVariant Then LeftForm = FormInVariant
    End If
    Answer = OperatorRule(Operation, LeftKind, LeftForm, Right.Kind, RightForm, Mode)
    If Not Answer.Allowed Then
        FoldOperator = Answer.BuildError
        Exit Function
    End If
    If Answer.AlwaysFails <> 0 Then
        FoldOperator = Answer.AlwaysFails
        Exit Function
    End If
    Select Case Answer.Method
    Case MethodNone
        Value.Kind = KindError
    Case MethodIntegerChecked64
        Status = FoldWholeArithmetic(Operation, Left, Right, Answer, Settings, Value)
    Case MethodBitwise
        Status = FoldBitwise(Operation, Left, Right, Answer, Settings, Value)
    Case MethodSingleIEEE, MethodDoubleIEEE
        Status = FoldFloat(Operation, Left, Right, Answer, Settings, Value)
    Case MethodPower
        Status = FoldPower(Left, Right, Settings, Value)
    Case MethodCurrencyScaled
        Status = FoldCurrency(Operation, Left, Right, Settings, Value)
    Case MethodTextJoin
        Status = FoldJoin(Left, Right, Settings, Value)
    Case MethodTextCompare
        Status = FoldTextCompare(Operation, Left, Right, Answer, Settings, Value)
    Case MethodTextLike
        Status = FoldLike(Left, Right, Answer, Settings, Value)
    Case MethodNumericCompare
        Status = FoldNumericCompare(Operation, Left, Right, Answer.ConvertTo, Settings, Value)
    Case MethodCompareTextAsNumber
        Status = FoldTextAsNumber(Operation, Left, Right, Settings, Value)
    Case MethodCompareNumberBeforeText
        Value = BooleanConstant(OrderHolds(Operation, NumberBeforeText(Left, Right)))
    Case MethodNullPropagate
        Value = KindOnlyConstant(KindNull)
    Case MethodNullLogical
        Status = FoldNullLogical(Operation, Left, Right, Answer, Settings, Value)
    Case MethodDecimalExact, MethodTextCompareLocalBoolean, MethodCompareTextAsLocalBoolean
        ' Decimal arithmetic comes with CDec and the Variant (S8); in a constant a Decimal
        ' appears only after a Currency overflow. The regional words for True and False
        ' are not read yet.
        Status = FoldNotBuilt
    Case Else
        Status = FoldNotConstant
    End Select
    If Status = 0 Then
        Value.InVariant = (RightForm = FormInVariant)
        If LeftKind <> KindNone And LeftForm = FormInVariant Then Value.InVariant = True
        Result = Value
    End If
    FoldOperator = Status
End Function

' +, -, *, \, Mod and the minus sign on whole numbers (MethodIntegerChecked64): worked out
' in 128 bits; the result takes VB6's kind when it fits, else the next wider kind
' (language-spec 3.10). Beyond 64 bits it stays a 128-bit value between constants and
' becomes a Double in a Variant; beyond 128 bits it goes on as a Double.
Private Function FoldWholeArithmetic(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        Answer As OperatorAnswer, Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As Wide, B As Wide, R As Wide
    Dim LeftStatus As Long, RightStatus As Long
    Dim Fits As Boolean
    Dim Zero As Wide
    RightStatus = ToWideOperand(Right, Answer.ConvertTo, Settings, B)
    If Operation <> OperatorNegate Then LeftStatus = ToWideOperand(Left, Answer.ConvertTo, Settings, A)
    If LeftStatus = ErrorOverflow Or RightStatus = ErrorOverflow Then
        ' A Single, Double or text operand beyond 128 bits: \ and Mod work on its
        ' floating-point value (language-spec 3.11).
        If Answer.FloatWhenBeyond128 And (Operation = OperatorIntegerDivide Or Operation = OperatorModulo) Then
            FoldWholeArithmetic = FoldFloatWholeDivide(Operation, Left, Right, Settings, Result)
            Exit Function
        End If
    End If
    If LeftStatus <> 0 Then
        FoldWholeArithmetic = LeftStatus
        Exit Function
    End If
    If RightStatus <> 0 Then
        FoldWholeArithmetic = RightStatus
        Exit Function
    End If
    Zero = WideFromWhole(WholeFromLong(0))
    Select Case Operation
    Case OperatorAdd
        Fits = WideAdd(A, B, R)
    Case OperatorSubtract
        Fits = WideSubtract(A, B, R)
    Case OperatorMultiply
        Fits = WideMultiply(A, B, R)
    Case OperatorNegate
        Fits = WideNegate(B, R)
    Case OperatorIntegerDivide, OperatorModulo
        If WideCompare(B, Zero) = 0 Then
            FoldWholeArithmetic = Answer.ZeroDivisorError
            Exit Function
        End If
        If Operation = OperatorIntegerDivide Then Fits = WideDivide(A, B, R) Else Fits = WideModulo(A, B, R)
    End Select
    If Not Fits Then
        FoldWholeArithmetic = FoldBeyond128(Operation, Left, Right, Answer, Settings, Result)
        Exit Function
    End If
    If Answer.ResultKind = KindBoolean Then
        ' A declared Boolean \ or Mod a declared text gives a Boolean (OperatorRules).
        Result = BooleanConstant(WideCompare(R, Zero) <> 0)
        Exit Function
    End If
    FoldWholeArithmetic = WideResult(R, Answer.ResultKind, Answer.Overflow, Result)
End Function

' A whole-number result: VB6's kind when it fits, else the next wider kind; beyond 64
' bits a 128-bit value (OverflowExact128) or the nearest Double (OverflowToDouble).
Private Function WideResult(R As Wide, ByVal Kind As ValueKind, ByVal Overflow As OverflowRule, Result As ConstantValue) As Long
    Dim Value As Whole
    Dim Out As ConstantValue
    If WideToWhole(R, Value) Then
        Out.Kind = NarrowestKind(Value, Kind)
        Out.Number = Value
    ElseIf Overflow = OverflowToDouble Then
        Out.Kind = KindDouble
        Out.Number = WholePairToDouble(R.High, R.Low)
    Else
        Out.Kind = KindLongLong
        Out.Beyond64 = True
        Out.WideNumber = R
    End If
    Result = Out
End Function

' A whole-number intermediate beyond 128 bits goes on as a Double (language-spec 3.11):
' the operands are converted to Doubles and the operation is worked out on them. Given
' to a whole-number kind later, the value is error 6.
Private Function FoldBeyond128(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        Answer As OperatorAnswer, Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As ConstantValue, B As ConstantValue, Out As ConstantValue
    Dim Status As Long
    Status = FoldConversion(Right, KindDouble, Settings, B)
    If Status <> 0 Then
        FoldBeyond128 = Status
        Exit Function
    End If
    If Operation <> OperatorNegate Then
        Status = FoldConversion(Left, KindDouble, Settings, A)
        If Status <> 0 Then
            FoldBeyond128 = Status
            Exit Function
        End If
    End If
    Out.Kind = KindDouble
    Select Case Operation
    Case OperatorAdd
        Status = DoubleAdd(A.Number, B.Number, Out.Number)
    Case OperatorSubtract
        Status = DoubleSubtract(A.Number, B.Number, Out.Number)
    Case OperatorMultiply
        Status = DoubleMultiply(A.Number, B.Number, Out.Number)
    Case OperatorNegate
        Out.Number = DoubleNegate(B.Number)
    Case OperatorIntegerDivide
        Status = DoubleWholeDivide(A.Number, B.Number, Out.Number)
    Case OperatorModulo
        Status = DoubleWholeModulo(A.Number, B.Number, Out.Number)
    End Select
    If Status <> 0 Then
        FoldBeyond128 = Status
        Exit Function
    End If
    Out.FromBeyond128 = (Answer.Overflow = OverflowExact128)
    Result = Out
End Function

' \ and Mod when an operand is a Single, Double or text beyond 128 bits: worked out on the
' floating-point values (language-spec 3.11), a Double result.
Private Function FoldFloatWholeDivide(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As ConstantValue, B As ConstantValue, Out As ConstantValue
    Dim Status As Long
    Status = FoldConversion(Left, KindDouble, Settings, A)
    If Status = 0 Then Status = FoldConversion(Right, KindDouble, Settings, B)
    If Status <> 0 Then
        FoldFloatWholeDivide = Status
        Exit Function
    End If
    Out.Kind = KindDouble
    If Operation = OperatorIntegerDivide Then
        Status = DoubleWholeDivide(A.Number, B.Number, Out.Number)
    Else
        Status = DoubleWholeModulo(A.Number, B.Number, Out.Number)
    End If
    If Status = 0 Then Result = Out
    FoldFloatWholeDivide = Status
End Function

' An operand of a whole-number operation as 128 bits: a whole number as it is, a Boolean
' as -1 or 0, and a value with a fraction rounded to even (language-spec 3.11). Error 6
' for a value beyond 128 bits; error 13 for text that is not a number. ConvertTo Boolean
' reads the operand as a Boolean.
Private Function ToWideOperand(Value As ConstantValue, ByVal ConvertTo As ValueKind, Settings As RegionalText, Result As Wide) As Long
    Dim Converted As ConstantValue
    Dim Status As Long
    If ConvertTo = KindBoolean Then
        Status = FoldConversion(Value, KindBoolean, Settings, Converted)
        If Status = 0 Then Result = WideFromWhole(Converted.Number)
        ToWideOperand = Status
        Exit Function
    End If
    ToWideOperand = WideOf(Value, Settings, Result)
End Function

' The value as a 128-bit whole number, rounded to even. Error 6 beyond 128 bits, for a
' Double that stands for such a value, and for a NaN; 13 for text that is no number.
Private Function WideOf(Value As ConstantValue, Settings As RegionalText, Result As Wide) As Long
    Dim Bits As Whole
    Dim High As Whole, Low As Whole
    Dim Status As Long
    Dim Rounded As Wide
    Select Case Value.Kind
    Case KindBoolean, KindByte, KindInteger, KindLong, KindLongLong, KindLongPtr
        If Value.Beyond64 Then Result = Value.WideNumber Else Result = WideFromWhole(Value.Number)
    Case KindEmpty
        Result = WideFromWhole(WholeFromLong(0))
    Case KindSingle
        Status = SingleToWholePair(Value.Number, High, Low)
        If Status = 0 Then
            Result.High = High
            Result.Low = Low
        End If
    Case KindDouble, KindDate
        If Value.FromBeyond128 Then
            Status = ErrorOverflow
        Else
            Status = DoubleToWholePair(Value.Number, High, Low)
            If Status = 0 Then
                Result.High = High
                Result.Low = Low
            End If
        End If
    Case KindCurrency
        DivideRoundEven WideFromWhole(Value.Number), WideFromLongValue(10000), Rounded
        Result = Rounded
    Case KindDecimal
        Status = DecimalToWide(Value.DecimalNumber, Rounded)
        If Status = 0 Then Result = Rounded
    Case KindString
        Status = TextToNumber(Value.Text, Settings, Bits)
        If Status = 0 Then
            Status = DoubleToWholePair(Bits, High, Low)
            If Status = 0 Then
                Result.High = High
                Result.Low = Low
            End If
        End If
    Case Else
        Status = ErrorTypeMismatch
    End Select
    WideOf = Status
End Function

' And, Or, Xor, Eqv, Imp and Not (MethodBitwise) on the bits of the operands, rounded to
' whole numbers first; Byte results keep 8 bits (Not of a Byte is a Byte).
Private Function FoldBitwise(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        Answer As OperatorAnswer, Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As Wide, B As Wide, R As Wide
    Dim Status As Long
    Status = ToWideOperand(Right, Answer.ConvertTo, Settings, B)
    If Status = 0 And Operation <> OperatorNot Then Status = ToWideOperand(Left, Answer.ConvertTo, Settings, A)
    If Status <> 0 Then
        FoldBitwise = Status
        Exit Function
    End If
    R = BitwiseResult(Operation, A, B)
    If Answer.ResultKind = KindByte Then R = WideAnd(R, WideFromLongValue(255))
    If Answer.ResultKind = KindBoolean Then
        Result = BooleanConstant(WideCompare(R, WideFromLongValue(0)) <> 0)
        Exit Function
    End If
    FoldBitwise = WideResult(R, Answer.ResultKind, Answer.Overflow, Result)
End Function

' The bits of a logical operator's result; Not takes B only.
Private Function BitwiseResult(ByVal Operation As OperatorId, A As Wide, B As Wide) As Wide
    Select Case Operation
    Case OperatorAnd
        BitwiseResult = WideAnd(A, B)
    Case OperatorOr
        BitwiseResult = WideOr(A, B)
    Case OperatorXor
        BitwiseResult = WideXor(A, B)
    Case OperatorEqv
        BitwiseResult = WideNot(WideXor(A, B))
    Case OperatorImp
        BitwiseResult = WideOr(WideNot(A), B)
    Case Else
        BitwiseResult = WideNot(B)
    End Select
End Function

' +, -, *, / and the minus sign on Single or Double values (and a Date, which is a
' Double): IEEE arithmetic by SoftFloat. A Single result too large for a Single becomes
' the Double result; a Date result outside the range of dates stays a Double (language-
' spec 3.11). A divisor of 0 gives the answer's error; 0 / 0 is error 6.
Private Function FoldFloat(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        Answer As OperatorAnswer, Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As ConstantValue, B As ConstantValue, Out As ConstantValue
    Dim Status As Long
    Dim DateBits As Whole
    Status = FoldConversion(Right, Answer.ConvertTo, Settings, B)
    If Status = 0 And Operation <> OperatorNegate Then Status = FoldConversion(Left, Answer.ConvertTo, Settings, A)
    If Status <> 0 Then
        FoldFloat = Status
        Exit Function
    End If
    Out.Kind = Answer.ConvertTo
    If Answer.ConvertTo = KindSingle Then
        Select Case Operation
        Case OperatorAdd
            Status = SingleAdd(A.Number, B.Number, Out.Number)
        Case OperatorSubtract
            Status = SingleSubtract(A.Number, B.Number, Out.Number)
        Case OperatorMultiply
            Status = SingleMultiply(A.Number, B.Number, Out.Number)
        Case OperatorDivide
            Status = SingleDivide(A.Number, B.Number, Out.Number)
        Case OperatorNegate
            Out.Number = SingleNegate(B.Number)
        End Select
        If Status = FloatWidened Then
            Out.Kind = KindDouble
            Status = 0
        End If
    Else
        Select Case Operation
        Case OperatorAdd
            Status = DoubleAdd(A.Number, B.Number, Out.Number)
        Case OperatorSubtract
            Status = DoubleSubtract(A.Number, B.Number, Out.Number)
        Case OperatorMultiply
            Status = DoubleMultiply(A.Number, B.Number, Out.Number)
        Case OperatorDivide
            Status = DoubleDivide(A.Number, B.Number, Out.Number)
        Case OperatorNegate
            Out.Number = DoubleNegate(B.Number)
        End Select
    End If
    If Status = FloatDivisionByZero Then Status = Answer.ZeroDivisorError
    If Status <> 0 Then
        FoldFloat = Status
        Exit Function
    End If
    If Answer.ResultKind = KindDate And Out.Kind = KindDouble Then
        If DoubleToDate(Out.Number, DateBits) = 0 Then Out.Kind = KindDate
    End If
    Result = Out
End Function

' ^ by SoftFloat's one algorithm (Target-Design 6.9): error 5 for 0 to a negative power
' and a negative base with a fractional exponent, error 6 beyond the largest Double.
Private Function FoldPower(Left As ConstantValue, Right As ConstantValue, Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As ConstantValue, B As ConstantValue, Out As ConstantValue
    Dim Status As Long
    Status = FoldConversion(Left, KindDouble, Settings, A)
    If Status = 0 Then Status = FoldConversion(Right, KindDouble, Settings, B)
    If Status = 0 Then
        Out.Kind = KindDouble
        Status = DoublePower(A.Number, B.Number, Out.Number)
    End If
    If Status = 0 Then Result = Out
    FoldPower = Status
End Function

' +, -, * and the minus sign on Currency values (ten-thousandths in a Whole). A result
' beyond Currency's range becomes a Decimal while it fits 96 bits, then a Double
' (language-spec 3.11); a product is rounded to ten-thousandths, ties to even.
Private Function FoldCurrency(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As ConstantValue, B As ConstantValue
    Dim X As Wide, Y As Wide, R As Wide, Product As Wide
    Dim Status As Long
    Dim Value As Whole
    Status = FoldConversion(Right, KindCurrency, Settings, B)
    If Status = 0 And Operation <> OperatorNegate Then Status = FoldConversion(Left, KindCurrency, Settings, A)
    If Status <> 0 Then
        FoldCurrency = Status
        Exit Function
    End If
    X = WideFromWhole(A.Number)
    Y = WideFromWhole(B.Number)
    ' Two Currency values are below 2^63 each, so no result here leaves 128 bits.
    Select Case Operation
    Case OperatorAdd
        Status = BooleanStatus(WideAdd(X, Y, R))
    Case OperatorSubtract
        Status = BooleanStatus(WideSubtract(X, Y, R))
    Case OperatorNegate
        Status = BooleanStatus(WideNegate(Y, R))
    Case OperatorMultiply
        Status = BooleanStatus(WideMultiply(X, Y, Product))
        If Status = 0 Then DivideRoundEven Product, WideFromLongValue(10000), R
    End Select
    If Status <> 0 Then
        FoldCurrency = Status
        Exit Function
    End If
    If WideToWhole(R, Value) Then
        Result.Kind = KindCurrency
        Result.Number = Value
        Result.Beyond64 = False
        Result.FromBeyond128 = False
        Exit Function
    End If
    FoldCurrency = ScaledToDecimalOrDouble(R, 4, Result)
End Function

' A whole number of 10^-Places as a Decimal when it fits 96 bits, else the nearest
' Double.
Private Function ScaledToDecimalOrDouble(Scaled As Wide, ByVal Places As Long, Result As ConstantValue) As Long
    Dim Out As ConstantValue
    Dim Bits As Whole, Divisor As Whole
    Dim Status As Long
    If DecimalFromWide(Scaled, Places, Out.DecimalNumber) Then
        Out.Kind = KindDecimal
    Else
        Out.Kind = KindDouble
        Bits = WholePairToDouble(Scaled.High, Scaled.Low)
        Divisor = WholeToDouble(WideToWholeChecked(PowerOfTen(Places)))
        Status = DoubleDivide(Bits, Divisor, Out.Number)
    End If
    If Status = 0 Then Result = Out
    ScaledToDecimalOrDouble = Status
End Function

' & : both operands as text, Null as empty text (OperatorRules gives Null & Null itself
' as Null).
Private Function FoldJoin(Left As ConstantValue, Right As ConstantValue, Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As ConstantValue, B As ConstantValue
    Dim Status As Long
    If Left.Kind = KindNull Then A = TextConstant("") Else Status = FoldConversion(Left, KindString, Settings, A)
    If Status = 0 Then
        If Right.Kind = KindNull Then B = TextConstant("") Else Status = FoldConversion(Right, KindString, Settings, B)
    End If
    If Status = 0 Then Result = TextConstant(A.Text & B.Text)
    FoldJoin = Status
End Function

' A comparison of two texts. Option Compare Text compares by the locale's collation,
' which the folder does not have yet.
Private Function FoldTextCompare(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        Answer As OperatorAnswer, Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As ConstantValue, B As ConstantValue
    Dim Status As Long
    If Answer.TextMode = CompareText Then
        FoldTextCompare = FoldNotBuilt
        Exit Function
    End If
    Status = FoldConversion(Left, KindString, Settings, A)
    If Status = 0 Then Status = FoldConversion(Right, KindString, Settings, B)
    If Status = 0 Then Result = BooleanConstant(OrderHolds(Operation, StrComp(A.Text, B.Text, vbBinaryCompare)))
    FoldTextCompare = Status
End Function

' Like, by character codes (Option Compare Binary); Option Compare Text is not built yet.
Private Function FoldLike(Left As ConstantValue, Right As ConstantValue, Answer As OperatorAnswer, _
        Settings As RegionalText, Result As ConstantValue) As Long
    Dim A As ConstantValue, B As ConstantValue
    Dim Status As Long
    Dim Matches As Boolean
    If Answer.TextMode = CompareText Then
        FoldLike = FoldNotBuilt
        Exit Function
    End If
    Status = FoldConversion(Left, KindString, Settings, A)
    If Status = 0 Then Status = FoldConversion(Right, KindString, Settings, B)
    If Status = 0 Then Status = LikeMatches(A.Text, B.Text, Matches)
    If Status = 0 Then Result = BooleanConstant(Matches)
    FoldLike = Status
End Function

' A comparison of two numbers in the kind OperatorRules names.
Private Function FoldNumericCompare(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        ByVal Kind As ValueKind, Settings As RegionalText, Result As ConstantValue) As Long
    Dim Order As Long
    Dim Status As Long
    Status = CompareValues(Left, Right, Kind, Settings, Order)
    If Status = 0 Then Result = BooleanConstant(OrderHolds(Operation, Order))
    FoldNumericCompare = Status
End Function

' The order of two values compared in a kind: -1, 0 or 1.
Private Function CompareValues(Left As ConstantValue, Right As ConstantValue, ByVal Kind As ValueKind, _
        Settings As RegionalText, Order As Long) As Long
    Dim A As ConstantValue, B As ConstantValue
    Dim X As Wide, Y As Wide
    Dim Status As Long
    Select Case Kind
    Case KindByte
        ' A Boolean beside a Byte: True is the Byte 255.
        Status = FoldConversion(Left, KindByte, Settings, A)
        If Status = 0 Then Status = FoldConversion(Right, KindByte, Settings, B)
        If Status = 0 Then Order = WholeCompare(A.Number, B.Number)
    Case KindInteger, KindLong, KindLongLong, KindLongPtr
        Status = WideOf(Left, Settings, X)
        If Status = 0 Then Status = WideOf(Right, Settings, Y)
        If Status = 0 Then Order = WideCompare(X, Y)
    Case KindBoolean, KindCurrency
        Status = FoldConversion(Left, Kind, Settings, A)
        If Status = 0 Then Status = FoldConversion(Right, Kind, Settings, B)
        If Status = 0 Then Order = WholeCompare(A.Number, B.Number)
    Case KindSingle
        Status = FoldConversion(Left, KindSingle, Settings, A)
        If Status = 0 Then Status = FoldConversion(Right, KindSingle, Settings, B)
        If Status = 0 Then Order = SingleCompare(A.Number, B.Number)
    Case KindDouble, KindDate
        Status = FoldConversion(Left, Kind, Settings, A)
        If Status = 0 Then Status = FoldConversion(Right, Kind, Settings, B)
        If Status = 0 Then Order = DoubleCompare(A.Number, B.Number)
    Case KindDecimal
        Status = FoldNotBuilt
    Case Else
        Status = FoldNotConstant
    End Select
    CompareValues = Status
End Function

' N3 rule 2: a text held in a Variant beside a number is compared as a number when it is
' one; any other text is greater than the number.
Private Function FoldTextAsNumber(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        Settings As RegionalText, Result As ConstantValue) As Long
    Dim Bits As Whole
    Dim Order As Long
    Dim Status As Long
    Dim Number As ConstantValue
    If Left.Kind = KindString Then
        If TextToNumber(Left.Text, Settings, Bits) = 0 Then
            Number = FloatConstant(KindDouble, Bits)
            Status = CompareValues(Number, Right, KindDouble, Settings, Order)
        Else
            Order = 1
        End If
    Else
        If TextToNumber(Right.Text, Settings, Bits) = 0 Then
            Number = FloatConstant(KindDouble, Bits)
            Status = CompareValues(Left, Number, KindDouble, Settings, Order)
        Else
            Order = -1
        End If
    End If
    If Status = 0 Then Result = BooleanConstant(OrderHolds(Operation, Order))
    FoldTextAsNumber = Status
End Function

' N3 rule 3: a number and a text, both held in Variants: the number is smaller.
Private Function NumberBeforeText(Left As ConstantValue, Right As ConstantValue) As Long
    If Left.Kind = KindString Then NumberBeforeText = 1 Else NumberBeforeText = -1
End Function

' Tells whether a comparison holds for the order of its operands (-1, 0, 1).
Private Function OrderHolds(ByVal Operation As OperatorId, ByVal Order As Long) As Boolean
    Select Case Operation
    Case OperatorEqual
        OrderHolds = (Order = 0)
    Case OperatorNotEqual
        OrderHolds = (Order <> 0)
    Case OperatorLess
        OrderHolds = (Order < 0)
    Case OperatorGreater
        OrderHolds = (Order > 0)
    Case OperatorLessEqual
        OrderHolds = (Order <= 0)
    Case OperatorGreaterEqual
        OrderHolds = (Order >= 0)
    End Select
End Function

' And, Or and Imp with Null (MethodNullLogical; probe operators\kinds): Null And x is x
' when x is 0, else Null; Null Or x is x when x is not 0, else Null; Imp is (Not a) Or b.
Private Function FoldNullLogical(ByVal Operation As OperatorId, Left As ConstantValue, Right As ConstantValue, _
        Answer As OperatorAnswer, Settings As RegionalText, Result As ConstantValue) As Long
    Dim Other As Wide
    Dim Zero As Wide
    Dim Status As Long
    Dim GivesOther As Boolean
    Zero = WideFromLongValue(0)
    If Left.Kind = KindNull Then
        Status = ToWideOperand(Right, Answer.ConvertTo, Settings, Other)
    Else
        Status = ToWideOperand(Left, Answer.ConvertTo, Settings, Other)
        ' a Imp Null is (Not a) Or Null.
        If Operation = OperatorImp Then Other = WideNot(Other)
    End If
    If Status <> 0 Then
        FoldNullLogical = Status
        Exit Function
    End If
    If Answer.ResultKind = KindByte Then Other = WideAnd(Other, WideFromLongValue(255))
    If Operation = OperatorAnd Then
        GivesOther = (WideCompare(Other, Zero) = 0)
    Else
        GivesOther = (WideCompare(Other, Zero) <> 0)
    End If
    If Not GivesOther Then
        Result = KindOnlyConstant(KindNull)
    ElseIf Answer.ResultKind = KindBoolean Then
        Result = BooleanConstant(WideCompare(Other, Zero) <> 0)
    Else
        FoldNullLogical = WideResult(Other, Answer.ResultKind, Answer.Overflow, Result)
    End If
End Function

' ---------------------------------------------------------------------------------------
' Conversions
' ---------------------------------------------------------------------------------------

' Converts a constant value to a kind (a typed Const, an Optional default, an Enum value,
' an operand): VB6's conversion, as ConversionRule allows it.
Public Function FoldConversion(Value As ConstantValue, ByVal Target As ValueKind, Settings As RegionalText, Result As ConstantValue) As Long
    Dim Answer As ConversionAnswer
    Dim Out As ConstantValue
    Dim Status As Long
    Answer = ConversionRule(Value.Kind, Target)
    If Not Answer.Allowed Then
        FoldConversion = Answer.BuildError
        Exit Function
    End If
    Select Case Answer.Method
    Case ConvertAlwaysFails
        FoldConversion = Answer.AlwaysFails
        Exit Function
    Case ConvertUnknown
        Out.Kind = KindError
        Result = Out
        Exit Function
    Case ConvertFromVariant, ConvertDefaultMember, ConvertObjectReference, ConvertRefused
        FoldConversion = FoldNotConstant
        Exit Function
    Case ConvertToVariant
        Out = Value
        FinishUntypedConstant Out
        Result = Out
        Exit Function
    Case ConvertEmpty
        Status = EmptyAs(Target, Out)
    Case Else
        Select Case Target
        Case KindByte, KindInteger, KindLong, KindLongLong, KindLongPtr
            Status = ToWholeKind(Value, Target, Settings, Out)
        Case KindBoolean
            Status = ToBooleanKind(Value, Settings, Out)
        Case KindSingle
            Status = ToSingleKind(Value, Settings, Out)
        Case KindDouble
            Status = ToDoubleKind(Value, Settings, Out)
        Case KindCurrency
            Status = ToCurrencyKind(Value, Settings, Out)
        Case KindDecimal
            Status = ToDecimalKind(Value, Settings, Out)
        Case KindDate
            Status = ToDateKind(Value, Settings, Out)
        Case KindString
            Status = ToTextKind(Value, Settings, Out)
        Case Else
            Status = FoldNotConstant
        End Select
    End Select
    If Status = 0 Then Result = Out
    FoldConversion = Status
End Function

' Empty as a value of the target kind: 0, False, "" or the date 0.
Private Function EmptyAs(ByVal Target As ValueKind, Result As ConstantValue) As Long
    Select Case Target
    Case KindString
        Result = TextConstant("")
    Case KindBoolean
        Result = BooleanConstant(False)
    Case KindSingle
        Result = FloatConstant(KindSingle, WholeFromLong(0))
    Case KindDouble, KindDate
        Result = FloatConstant(Target, WholeFromLong(0))
    Case KindDecimal
        Result.Kind = KindDecimal
        Result.DecimalNumber.High = WholeFromLong(0)
        Result.DecimalNumber.Low = WholeFromLong(0)
    Case Else
        Result = WholeConstant(Target, WholeFromLong(0))
    End Select
End Function

' To Byte, Integer, Long, LongLong or LongPtr: rounded to even, error 6 when it does not
' fit. True is -1, and 255 in a Byte (measured).
Private Function ToWholeKind(Value As ConstantValue, ByVal Target As ValueKind, Settings As RegionalText, Result As ConstantValue) As Long
    Dim W As Wide
    Dim Number As Whole
    Dim Status As Long
    If Value.Kind = KindBoolean And Target = KindByte Then
        If WholeCompare(Value.Number, WholeFromLong(0)) <> 0 Then Number = WholeFromLong(255) Else Number = WholeFromLong(0)
        Result = WholeConstant(KindByte, Number)
        Exit Function
    End If
    Status = WideOf(Value, Settings, W)
    If Status <> 0 Then
        ToWholeKind = Status
        Exit Function
    End If
    If Not WideToWhole(W, Number) Then
        ToWholeKind = ErrorOverflow
        Exit Function
    End If
    If Not WholeFitsKind(Number, Target) Then
        ToWholeKind = ErrorOverflow
        Exit Function
    End If
    Result = WholeConstant(Target, Number)
End Function

' Tells whether a whole number fits a whole-number kind.
Private Function WholeFitsKind(Value As Whole, ByVal Kind As ValueKind) As Boolean
    Select Case Kind
    Case KindByte
        WholeFitsKind = (NarrowestKind(Value, KindByte) = KindByte)
    Case KindInteger
        WholeFitsKind = (NarrowestKind(Value, KindInteger) = KindInteger)
    Case KindLong
        WholeFitsKind = (NarrowestKind(Value, KindLong) = KindLong)
    Case Else
        WholeFitsKind = True
    End Select
End Function

' To Boolean: any value other than 0 is True; text is True, False or a number.
Private Function ToBooleanKind(Value As ConstantValue, Settings As RegionalText, Result As ConstantValue) As Long
    Dim W As Wide
    Dim Truth As Boolean
    Dim Status As Long
    Select Case Value.Kind
    Case KindString
        Status = TextToBoolean(Value.Text, Settings, Truth)
    Case KindSingle
        Truth = (SingleCompare(Value.Number, WholeFromLong(0)) <> FloatEqual)
    Case KindDouble, KindDate
        Truth = (DoubleCompare(Value.Number, WholeFromLong(0)) <> FloatEqual)
    Case KindDecimal
        Truth = Not (WholeCompare(Value.DecimalNumber.High, WholeFromLong(0)) = 0 _
            And WholeCompare(Value.DecimalNumber.Low, WholeFromLong(0)) = 0)
    Case Else
        If Value.Beyond64 Then W = Value.WideNumber Else W = WideFromWhole(Value.Number)
        Truth = (WideCompare(W, WideFromLongValue(0)) <> 0)
    End Select
    If Status = 0 Then Result = BooleanConstant(Truth)
    ToBooleanKind = Status
End Function

' To Single: rounded once to the nearest Single; error 6 beyond the largest Single.
Private Function ToSingleKind(Value As ConstantValue, Settings As RegionalText, Result As ConstantValue) As Long
    Dim Bits As Whole
    Dim Status As Long
    Dim AsDouble As ConstantValue
    Select Case Value.Kind
    Case KindSingle
        Bits = Value.Number
    Case KindString
        Status = TextToNumberAsSingle(Value.Text, Settings, Bits)
    Case KindDecimal
        Status = DecimalToSingle(Value.DecimalNumber, Bits)
    Case KindBoolean, KindByte, KindInteger, KindLong, KindLongLong, KindLongPtr
        If Value.Beyond64 Then
            Bits = WholePairToSingle(Value.WideNumber.High, Value.WideNumber.Low)
        Else
            Bits = WholeToSingle(Value.Number)
        End If
    Case Else
        ' Double, Date, Currency: through the Double, as the run-time conversion does.
        Status = ToDoubleKind(Value, Settings, AsDouble)
        If Status = 0 Then Status = DoubleToSingle(AsDouble.Number, Bits)
    End Select
    If Status = 0 Then Result = FloatConstant(KindSingle, Bits)
    ToSingleKind = Status
End Function

' To Double: rounded once to the nearest Double.
Private Function ToDoubleKind(Value As ConstantValue, Settings As RegionalText, Result As ConstantValue) As Long
    Dim Bits As Whole
    Dim Status As Long
    Select Case Value.Kind
    Case KindDouble, KindDate
        Bits = Value.Number
    Case KindSingle
        Bits = SingleToDouble(Value.Number)
    Case KindCurrency
        Bits = CurrencyToDouble(Value.Number)
    Case KindDecimal
        Status = DecimalToDouble(Value.DecimalNumber, Bits)
    Case KindString
        Status = TextToNumber(Value.Text, Settings, Bits)
    Case Else
        If Value.Beyond64 Then
            Bits = WholePairToDouble(Value.WideNumber.High, Value.WideNumber.Low)
        Else
            Bits = WholeToDouble(Value.Number)
        End If
    End Select
    If Status = 0 Then
        Result = FloatConstant(KindDouble, Bits)
        Result.FromBeyond128 = Value.FromBeyond128
    End If
    ToDoubleKind = Status
End Function

' To Currency: the value times 10,000, rounded to even; error 6 beyond its range.
Private Function ToCurrencyKind(Value As ConstantValue, Settings As RegionalText, Result As ConstantValue) As Long
    Dim W As Wide, Scaled As Wide
    Dim Number As Whole
    Dim Status As Long
    Dim AsDouble As ConstantValue
    Select Case Value.Kind
    Case KindCurrency
        Number = Value.Number
    Case KindDecimal
        Status = DecimalToScaled(Value.DecimalNumber, 4, Scaled)
        If Status = 0 Then
            If Not WideToWhole(Scaled, Number) Then Status = ErrorOverflow
        End If
    Case KindBoolean, KindByte, KindInteger, KindLong, KindLongLong, KindLongPtr, KindEmpty
        If Value.Beyond64 Then W = Value.WideNumber Else W = WideFromWhole(Value.Number)
        If Not WideMultiply(W, WideFromLongValue(10000), Scaled) Then
            Status = ErrorOverflow
        ElseIf Not WideToWhole(Scaled, Number) Then
            Status = ErrorOverflow
        End If
    Case Else
        Status = ToDoubleKind(Value, Settings, AsDouble)
        If Status = 0 Then
            If AsDouble.FromBeyond128 Then Status = ErrorOverflow Else Status = DoubleToCurrency(AsDouble.Number, Number)
        End If
    End Select
    If Status = 0 Then
        Result.Kind = KindCurrency
        Result.Number = Number
    End If
    ToCurrencyKind = Status
End Function

' To Decimal: exact for whole numbers and Currency; Single and Double through SoftFloat
' (15 and 7 significant digits, as VB6's CDec).
Private Function ToDecimalKind(Value As ConstantValue, Settings As RegionalText, Result As ConstantValue) As Long
    Dim W As Wide
    Dim Out As ConstantValue
    Dim Status As Long
    Dim AsDouble As ConstantValue
    Out.Kind = KindDecimal
    Select Case Value.Kind
    Case KindDecimal
        Out.DecimalNumber = Value.DecimalNumber
    Case KindCurrency
        If Not DecimalFromWide(WideFromWhole(Value.Number), 4, Out.DecimalNumber) Then Status = ErrorOverflow
    Case KindSingle
        Status = SingleToDecimal(Value.Number, Out.DecimalNumber)
    Case KindBoolean, KindByte, KindInteger, KindLong, KindLongLong, KindLongPtr
        If Value.Beyond64 Then W = Value.WideNumber Else W = WideFromWhole(Value.Number)
        If Not DecimalFromWide(W, 0, Out.DecimalNumber) Then Status = ErrorOverflow
    Case Else
        Status = ToDoubleKind(Value, Settings, AsDouble)
        If Status = 0 Then Status = DoubleToDecimal(AsDouble.Number, Out.DecimalNumber)
    End Select
    If Status = 0 Then Result = Out
    ToDecimalKind = Status
End Function

' To Date: the Double it is, within VB6's range of dates (error 6; 13 for a Decimal,
' measured); text is read as a date.
Private Function ToDateKind(Value As ConstantValue, Settings As RegionalText, Result As ConstantValue) As Long
    Dim Bits As Whole
    Dim Status As Long
    Dim AsDouble As ConstantValue
    If Value.Kind = KindString Then
        Status = TextToDate(Value.Text, Settings, Bits)
    Else
        Status = ToDoubleKind(Value, Settings, AsDouble)
        If Status = 0 Then Status = DoubleToDate(AsDouble.Number, Bits)
        If Status = ErrorOverflow And Value.Kind = KindDecimal Then Status = ErrorTypeMismatch
    End If
    If Status = 0 Then Result = FloatConstant(KindDate, Bits)
    ToDateKind = Status
End Function

' To text, as CStr writes the value with the regional settings.
Private Function ToTextKind(Value As ConstantValue, Settings As RegionalText, Result As ConstantValue) As Long
    Dim Text As String
    Dim Status As Long
    Status = ValueToText(Value, Settings, Text)
    If Status = 0 Then Result = TextConstant(Text)
    ToTextKind = Status
End Function

' ---------------------------------------------------------------------------------------
' Whole numbers in 128 bits, and Decimal values
' ---------------------------------------------------------------------------------------

' A Long as 128 bits.
Public Function WideFromLongValue(ByVal Value As Long) As Wide
    WideFromLongValue = WideFromWhole(WholeFromLong(Value))
End Function

' A value known to fit 64 bits, as a Whole.
Private Function WideToWholeChecked(Value As Wide) As Whole
    Dim Number As Whole
    If WideToWhole(Value, Number) Then WideToWholeChecked = Number
End Function

' 10 to the power Count (0 to 38) as 128 bits.
Public Function PowerOfTen(ByVal Count As Long) As Wide
    Dim Power As Wide, Ten As Wide, Next10 As Wide
    Dim Index As Long
    Power = WideFromLongValue(1)
    Ten = WideFromLongValue(10)
    For Index = 1 To Count
        If WideMultiply(Power, Ten, Next10) Then Power = Next10
    Next
    PowerOfTen = Power
End Function

' N / D rounded to the nearest whole number, ties to even; D is positive.
Public Sub DivideRoundEven(N As Wide, D As Wide, Result As Wide)
    Dim Quotient As Wide, Remainder As Wide, Twice As Wide, Direction As Wide, Adjusted As Wide
    Dim Order As Long
    If Not WideDivide(N, D, Quotient) Then Exit Sub
    If Not WideModulo(N, D, Remainder) Then Exit Sub
    If WideCompare(Remainder, WideFromLongValue(0)) < 0 Then
        If Not WideNegate(Remainder, Remainder) Then Exit Sub
        Direction = WideFromLongValue(-1)
    Else
        Direction = WideFromLongValue(1)
    End If
    ' The remainder is below D, so twice it fits 128 bits.
    If WideAdd(Remainder, Remainder, Twice) Then
        Order = WideCompare(Twice, D)
        If Order > 0 Or (Order = 0 And WideIsOdd(Quotient)) Then
            If WideAdd(Quotient, Direction, Adjusted) Then Quotient = Adjusted
        End If
    End If
    Result = Quotient
End Sub

' Tells whether a 128-bit whole number is odd.
Private Function WideIsOdd(Value As Wide) As Boolean
    WideIsOdd = (WholeCompare(WholeAnd(Value.Low, WholeFromLong(1)), WholeFromLong(0)) <> 0)
End Function

' A whole number of 10^-Places as a Decimal; False when its size needs more than 96 bits.
Public Function DecimalFromWide(Scaled As Wide, ByVal Places As Long, Result As DecimalValue) As Boolean
    Dim Magnitude As Wide
    Dim Negative As Boolean
    Negative = (WideCompare(Scaled, WideFromLongValue(0)) < 0)
    If Negative Then
        If Not WideNegate(Scaled, Magnitude) Then Exit Function
    Else
        Magnitude = Scaled
    End If
    ' Below 2^96: the upper half below 2^32.
    If WholeCompare(Magnitude.High, WholeShiftLeft(WholeFromLong(1), 32)) >= 0 Then Exit Function
    Result.High = Magnitude.High
    Result.Low = Magnitude.Low
    Result.Places = Places
    Result.Negative = Negative
    DecimalFromWide = True
End Function

' A Decimal's whole number of 10^-Places, with its sign, as 128 bits.
Private Function DecimalScaledWide(Value As DecimalValue) As Wide
    Dim Magnitude As Wide, Negated As Wide
    Magnitude.High = Value.High
    Magnitude.Low = Value.Low
    If Value.Negative Then
        If WideNegate(Magnitude, Negated) Then Magnitude = Negated
    End If
    DecimalScaledWide = Magnitude
End Function

' A Decimal rounded to a whole number, ties to even. Error 5 for a value that is no
' Decimal.
Private Function DecimalToWide(Value As DecimalValue, Result As Wide) As Long
    DecimalToWide = DecimalToScaled(Value, 0, Result)
End Function

' A Decimal as a whole number of 10^-Places, rounded to even. Error 5 for a value that is
' no Decimal.
Private Function DecimalToScaled(Value As DecimalValue, ByVal Places As Long, Result As Wide) As Long
    Dim Scaled As Wide, Product As Wide
    If Value.Places < 0 Or Value.Places > 28 Then
        DecimalToScaled = ErrorInvalidCall
        Exit Function
    End If
    Scaled = DecimalScaledWide(Value)
    If Places >= Value.Places Then
        ' At most 96 bits times 10^4: the product fits 128 bits.
        If WideMultiply(Scaled, PowerOfTen(Places - Value.Places), Product) Then
            Result = Product
        Else
            DecimalToScaled = ErrorOverflow
        End If
    Else
        DivideRoundEven Scaled, PowerOfTen(Value.Places - Places), Result
    End If
End Function

' 0 when True, else error 6.
Private Function BooleanStatus(ByVal Fits As Boolean) As Long
    If Not Fits Then BooleanStatus = ErrorOverflow
End Function
