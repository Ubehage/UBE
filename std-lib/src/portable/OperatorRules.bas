Attribute VB_Name = "OperatorRules"
' The one table of VB6's rules for operators and conversions (Target-Design 6.9).
'
' OperatorRule answers, for an operator, the kinds and forms of its operands and the
' compare mode: the kind of the result, the kind both operands are converted to, the
' method that works the operation out, whether a whole-number result widens (language-spec
' 3.10, 3.11; Target-Design 6.8) and which run-time errors are certain. ConversionRule
' answers, for a pair of kinds, whether the conversion is allowed when the program is
' built, how it is done and which run-time errors it can raise. NarrowestKind gives the
' kind a widened whole-number result takes.
'
' The binder, the constant folder and the library's Variant operations all ask this
' module, so each rule lives in one place. The answers follow VB6 as measured in
' compiler\vb6-measurements\EXPRESSIONS.md and NUMBERS.md, the differences that
' lang-doc\language-spec.md states, and VB6's documented behaviour where neither covers a
' case; the gate std-lib\tests\operator-rules checks every answer and names its source.
'
' Shared source: this module keeps to the profile of Target-Design 5.7. It holds no state.
Option Explicit

' The kinds of value the rules know: VB6's types, the values only a Variant holds, and
' the kind of an expression whose error was already reported.
Public Enum ValueKind
    KindNone = 0
    KindBoolean = 1
    KindByte = 2
    KindInteger = 3
    KindLong = 4
    KindLongLong = 5
    KindLongPtr = 6
    KindSingle = 7
    KindDouble = 8
    KindCurrency = 9
    KindDecimal = 10
    KindDate = 11
    KindString = 12
    ' A declared Variant: what it holds is known only when the program runs.
    KindVariant = 13
    KindEmpty = 14
    KindNull = 15
    ' An object reference, Nothing included.
    KindObject = 16
    ' VB6's Error value (CVErr), which only a Variant holds.
    KindErrorValue = 17
    ' Unknown, after a reported error (Target-Design 6.7): no second message follows.
    KindError = 18
End Enum

' The largest member of ValueKind.
Public Const LastValueKind As Long = 18

' VB6's operators. Not and the minus sign before one value take only a right operand.
Public Enum OperatorId
    OperatorAdd = 1
    OperatorSubtract = 2
    OperatorMultiply = 3
    OperatorDivide = 4
    OperatorIntegerDivide = 5
    OperatorModulo = 6
    OperatorPower = 7
    OperatorJoin = 8
    OperatorEqual = 9
    OperatorNotEqual = 10
    OperatorLess = 11
    OperatorGreater = 12
    OperatorLessEqual = 13
    OperatorGreaterEqual = 14
    OperatorLike = 15
    OperatorIs = 16
    OperatorAnd = 17
    OperatorOr = 18
    OperatorXor = 19
    OperatorEqv = 20
    OperatorImp = 21
    OperatorNot = 22
    OperatorNegate = 23
End Enum

' The largest member of OperatorId.
Public Const LastOperator As Long = 23

' Where an operand comes from. VB6 widens an overflowing result only when an operand is
' held in a Variant (NUMBERS.md E9), and compares a Variant beside a declared value by
' other rules than two Variants (NUMBERS.md N3). Empty, Null and Error values are always
' held in a Variant.
Public Enum OperandForm
    FormTyped = 0
    ' A number or text written in the program, or a constant (language-spec 3.10).
    FormConstant = 1
    FormInVariant = 2
End Enum

' Option Compare of the module where an operator is used. CompareNone in an answer means
' that the method compares no text.
Public Enum CompareMode
    CompareNone = -1
    CompareBinary = 0
    CompareText = 1
End Enum

' How an operation is worked out.
Public Enum OperatorMethod
    ' No operation: an operand is of the kind Error, already reported.
    MethodNone = 0
    ' Refused when the program is built.
    MethodRefused = 1
    ' Whole numbers in 64 bits; error 6 only beyond 64 bits (language-spec 3.11).
    MethodIntegerChecked64 = 2
    ' And, Or, Xor, Eqv, Imp and Not on the bits of the operands.
    MethodBitwise = 3
    ' IEEE arithmetic, correctly rounded (language-spec 4).
    MethodSingleIEEE = 4
    MethodDoubleIEEE = 5
    ' ^ by the one algorithm of Target-Design 6.9.
    MethodPower = 6
    ' Currency: whole numbers scaled by 10,000.
    MethodCurrencyScaled = 7
    MethodDecimalExact = 8
    MethodTextJoin = 9
    ' Text compared by the compare mode the answer names.
    MethodTextCompare = 10
    MethodTextLike = 11
    ' Numbers compared in the kind both are converted to.
    MethodNumericCompare = 12
    ' A text held in a Variant beside a declared number: a text that is a number is
    ' compared as a number, any other text is greater than the number (NUMBERS.md N3 rule 2).
    MethodCompareTextAsNumber = 13
    ' A number and a text, both held in Variants: the number is smaller (N3 rule 3).
    MethodCompareNumberBeforeText = 14
    ' Is: the same object or not.
    MethodReferenceCompare = 15
    ' The result is Null.
    MethodNullPropagate = 16
    ' And, Or, Imp with Null: Null, or the other operand's value where it decides the result.
    MethodNullLogical = 17
    ' The object's default member is read, and the operator is applied to its value.
    MethodDefaultMember = 18
    ' Decided when the program runs, by this table, from what the Variant holds.
    MethodVariantDynamic = 19
    ' The operation always fails when it runs, with the error the answer names.
    MethodAlwaysFails = 20
    ' N3 rule 1 with a Boolean held in a Variant beside a declared text: compared as text,
    ' the Boolean written as the regional word for True or False ("Sand" on a Danish
    ' machine), not as CStr writes it (NUMBERS.md "A Boolean beside text").
    MethodTextCompareLocalBoolean = 21
    ' N3 rule 2 beside a declared Boolean: a text held in a Variant is read as a Boolean
    ' with the regional words and numbers ("Sand", "-1", "1" are True); any other text is
    ' greater (NUMBERS.md "A Boolean beside text").
    MethodCompareTextAsLocalBoolean = 22
End Enum

' How a conversion is done.
Public Enum ConversionMethod
    ConvertSame = 0
    ' Every value of the source fits the target exactly.
    ConvertExact = 1
    ' A whole number into a narrower whole number, error 6 when it does not fit.
    ConvertRangeChecked = 2
    ' To a whole number, rounded to even (Target-Design 7.2).
    ConvertRoundToEven = 3
    ' To Single or Double, rounded to the nearest value (NUMBERS.md N4 for Double to Single).
    ConvertFloatRound = 4
    ' To Currency: the value times 10,000, rounded.
    ConvertScaled = 5
    ConvertToDecimal = 6
    ' To Date, with VB6's range of years 100 to 9999.
    ConvertToDate = 7
    ' To Boolean: any value other than 0 is True.
    ConvertToBoolean = 8
    ' From Boolean: True is -1, and 255 in a Byte (measured).
    ConvertFromBoolean = 9
    ' Text read as a number, a date or a Boolean, with the regional settings.
    ConvertParseText = 10
    ' A value written as text, with the regional settings.
    ConvertFormatText = 11
    ' Empty becomes 0, "", False or the zero date.
    ConvertEmpty = 12
    ConvertToVariant = 13
    ' Decided when the program runs, from what the Variant holds.
    ConvertFromVariant = 14
    ' The object's default member is read and converted.
    ConvertDefaultMember = 15
    ' An object reference to another object reference.
    ConvertObjectReference = 16
    ' Allowed when the program is built, but always fails when it runs.
    ConvertAlwaysFails = 17
    ConvertRefused = 18
    ' From or to the kind Error, already reported: nothing is checked.
    ConvertUnknown = 19
End Enum

' What a result that does not fit its kind does (language-spec 3.10, 3.11, "The same rule
' for every kind"). Between typed values the calculation goes on in the larger kind and
' only the final value must fit where it is stored (error 6 there).
Public Enum OverflowRule
    ' Error 6 when the statement runs; a build error in a declaration (Target-Design 6.10):
    ' a Double result, which no larger kind holds.
    OverflowError = 0
    ' It becomes a Double: a Single, a Date or a Decimal result in every form, and a
    ' whole result beyond 64 bits with an operand held in a Variant.
    OverflowToDouble = 1
    ' A whole-number intermediate between typed values or constants goes on exactly in
    ' 128 bits; an intermediate beyond 128 bits is error 6 when the final value goes
    ' into a whole-number kind, and goes on as a Double when it goes into a Single,
    ' Double or Variant: the destination decides, so the binder and the lowering
    ' apply it (language-spec 3.11, "What still fails"; Target-Design 6.8).
    OverflowExact128 = 2
    ' A Currency result becomes a Decimal while it fits 96 bits, beyond that a Double:
    ' money stays exact to the last digit.
    OverflowToDecimal = 3
End Enum

' The run-time errors a conversion can raise, as a set of flags.
Public Enum RunErrorFlags
    RunErrorOverflow = 1
    RunErrorTypeMismatch = 2
    RunErrorInvalidNull = 4
    RunErrorObjectVariable = 8
    RunErrorNoDefaultMember = 16
    RunErrorObjectRequired = 32
End Enum

' The answer for one operator.
Public Type OperatorAnswer
    ' False: the program is refused when it is built, with BuildError.
    Allowed As Boolean
    BuildError As Long
    ResultKind As ValueKind
    ' The kind both operands are converted to; KindNone when the method takes each
    ' operand as it is.
    ConvertTo As ValueKind
    Method As OperatorMethod
    ' The operation is worked out in 64 bits. Where no variable gives the result its kind,
    ' it takes ResultKind when it fits, else the next wider of Byte, Integer, Long,
    ' LongLong (NarrowestKind; Target-Design 6.8). An operand rounded to a whole number
    ' (from Single, Double, Currency, Decimal, Date or text) is carried exactly in 128
    ' bits when it does not fit 64 (language-spec 3.11).
    Wide64 As Boolean
    ' \ and Mod with a Single, Double or text operand whose rounded value does not fit 128
    ' bits: Mod is worked out exactly on the floating-point value, and \ gives the exact
    ' quotient cut towards zero, then rounded to the nearest Double; a divisor that rounds
    ' to 0 stays error 11 (language-spec 3.11). When False such an operand is error 6 (the
    ' logical operators: no kind holds its bits).
    FloatWhenBeyond128 As Boolean
    ' What a result that does not fit does (beyond 64 bits for Wide64, beyond the range
    ' of its kind otherwise).
    Overflow As OverflowRule
    ' The compare mode the method uses for text, or CompareNone.
    TextMode As CompareMode
    ' The error for a divisor of 0 (not 0 / 0, which is always error 6); 0 when there is
    ' no division.
    ZeroDivisorError As Long
    ' Not 0: the operation always fails with this error when it runs.
    AlwaysFails As Long
End Type

' The answer for one conversion.
Public Type ConversionAnswer
    ' False: the program is refused when it is built, with BuildError.
    Allowed As Boolean
    BuildError As Long
    Method As ConversionMethod
    ' The run-time errors it can raise (RunErrorFlags); 0 when it cannot fail.
    Errors As Long
    ' Not 0: the conversion always fails with this error when it runs.
    AlwaysFails As Long
End Type

Private Const ErrorOverflow As Long = 6
Private Const ErrorDivisionByZero As Long = 11
Private Const ErrorTypeMismatch As Long = 13
Private Const ErrorObjectRequired As Long = 424
Private Const ErrorInvalidNull As Long = 94

' The rule for one operator: the kind of its result, the kind both operands are converted
' to, the method, whether it widens and the errors that are certain. LeftKind is KindNone
' for Not and the minus sign. The forms say where each operand comes from; Mode is the
' Option Compare of the module where the operator is used.
Public Function OperatorRule(ByVal Operation As OperatorId, ByVal LeftKind As ValueKind, ByVal LeftForm As OperandForm, _
        ByVal RightKind As ValueKind, ByVal RightForm As OperandForm, ByVal Mode As CompareMode) As OperatorAnswer
    Dim Answer As OperatorAnswer
    Answer.Allowed = True
    Answer.ResultKind = KindError
    Answer.ConvertTo = KindNone
    Answer.Overflow = OverflowError
    Answer.TextMode = CompareNone
    If Not OperandsMatch(Operation, LeftKind, RightKind) Then
        Answer.Allowed = False
        Answer.BuildError = ErrorTypeMismatch
        Answer.Method = MethodRefused
    ElseIf LeftKind = KindError Or RightKind = KindError Then
        Answer.Method = MethodNone
    ElseIf Operation = OperatorIs Then
        ReferenceRule LeftKind, LeftForm, RightKind, RightForm, Answer
    ElseIf LeftKind = KindVariant Or RightKind = KindVariant Then
        Answer.ResultKind = KindVariant
        Answer.Method = MethodVariantDynamic
    ElseIf IsSpecialKind(LeftKind) Or IsSpecialKind(RightKind) Then
        SpecialRule Operation, LeftKind, LeftForm, RightKind, RightForm, Answer
    Else
        ValueRule Operation, LeftKind, LeftForm, RightKind, RightForm, Mode, Answer
    End If
    OperatorRule = Answer
End Function

' Tells whether the operator and the operand kinds fit together: Not and the minus sign
' take a right operand only, every other operator two operands.
Private Function OperandsMatch(ByVal Operation As OperatorId, ByVal LeftKind As ValueKind, ByVal RightKind As ValueKind) As Boolean
    If Operation < OperatorAdd Or Operation > LastOperator Then Exit Function
    If LeftKind < KindNone Or LeftKind > LastValueKind Then Exit Function
    If RightKind <= KindNone Or RightKind > LastValueKind Then Exit Function
    If Operation = OperatorNot Or Operation = OperatorNegate Then
        OperandsMatch = (LeftKind = KindNone)
    Else
        OperandsMatch = (LeftKind <> KindNone)
    End If
End Function

' The rule for Is. Two objects (or Variants that may hold them) are compared as
' references. A declared value that is not an object is refused when the program is
' built; a Variant that holds no object fails with error 424 when it runs.
Private Sub ReferenceRule(ByVal LeftKind As ValueKind, ByVal LeftForm As OperandForm, ByVal RightKind As ValueKind, _
        ByVal RightForm As OperandForm, Answer As OperatorAnswer)
    If DeclaredValue(LeftKind, LeftForm) Or DeclaredValue(RightKind, RightForm) Then
        Answer.Allowed = False
        Answer.BuildError = ErrorTypeMismatch
        Answer.Method = MethodRefused
    ElseIf ObjectLike(LeftKind) And ObjectLike(RightKind) Then
        Answer.ResultKind = KindBoolean
        Answer.Method = MethodReferenceCompare
    Else
        Answer.ResultKind = KindBoolean
        Answer.Method = MethodAlwaysFails
        Answer.AlwaysFails = ErrorObjectRequired
    End If
End Sub

' Tells whether an operand may hold an object: an object, or a declared Variant.
Private Function ObjectLike(ByVal Kind As ValueKind) As Boolean
    ObjectLike = (Kind = KindObject Or Kind = KindVariant)
End Function

' Tells whether an operand is a value of a VB6 type that is not an object and is not
' held in a Variant.
Private Function DeclaredValue(ByVal Kind As ValueKind, ByVal Form As OperandForm) As Boolean
    If Form = FormInVariant Then Exit Function
    DeclaredValue = (Kind >= KindBoolean And Kind <= KindString)
End Function

' Tells whether an operand is held in a Variant: by its form, or because only a Variant
' holds a value of its kind.
Private Function HeldInVariant(ByVal Kind As ValueKind, ByVal Form As OperandForm) As Boolean
    Select Case Kind
    Case KindVariant, KindEmpty, KindNull, KindErrorValue
        HeldInVariant = True
    Case KindNone
        HeldInVariant = False
    Case Else
        HeldInVariant = (Form = FormInVariant)
    End Select
End Function

' Tells whether a kind is an object, an Error value or Null, whose rules come before the
' kinds of the values.
Private Function IsSpecialKind(ByVal Kind As ValueKind) As Boolean
    IsSpecialKind = (Kind = KindObject Or Kind = KindErrorValue Or Kind = KindNull)
End Function

' The rule when an operand is an object, an Error value or Null (no operand is a declared
' Variant). Which one decides depends on the operator (probe operators\kinds, NUMBERS.md
' "Operators on every kind"): for +, -, * and / an Error value fails with 13 first, then
' Null gives Null, then an object's default member is read; for comparisons an object's
' default member is read first, two Error values are compared, an Error value beside
' anything else fails with 13, then Null; for every other operator the left operand
' decides before the right, an object by its default member, an Error value with 13, and
' Null comes last.
Private Sub SpecialRule(ByVal Operation As OperatorId, ByVal LeftKind As ValueKind, ByVal LeftForm As OperandForm, _
        ByVal RightKind As ValueKind, ByVal RightForm As OperandForm, Answer As OperatorAnswer)
    Select Case Operation
    Case OperatorAdd, OperatorSubtract, OperatorMultiply, OperatorDivide
        If LeftKind = KindErrorValue Or RightKind = KindErrorValue Then
            SetAlwaysFails Answer
        ElseIf LeftKind = KindNull Or RightKind = KindNull Then
            NullRule Operation, LeftKind, LeftForm, RightKind, RightForm, Answer
        Else
            SetDefaultMember Answer
        End If
    Case OperatorEqual, OperatorNotEqual, OperatorLess, OperatorGreater, OperatorLessEqual, OperatorGreaterEqual
        If LeftKind = KindObject Or RightKind = KindObject Then
            SetDefaultMember Answer
        ElseIf LeftKind = KindErrorValue And RightKind = KindErrorValue Then
            Answer.ResultKind = KindBoolean
            Answer.ConvertTo = KindErrorValue
            Answer.Method = MethodNumericCompare
        ElseIf LeftKind = KindErrorValue Or RightKind = KindErrorValue Then
            SetAlwaysFails Answer
        Else
            NullRule Operation, LeftKind, LeftForm, RightKind, RightForm, Answer
        End If
    Case Else
        If LeftKind = KindObject Then
            SetDefaultMember Answer
        ElseIf LeftKind = KindErrorValue Then
            SetAlwaysFails Answer
        ElseIf RightKind = KindObject Then
            SetDefaultMember Answer
        ElseIf RightKind = KindErrorValue Then
            SetAlwaysFails Answer
        Else
            NullRule Operation, LeftKind, LeftForm, RightKind, RightForm, Answer
        End If
    End Select
End Sub

' Sets the rule of an operand that is an object: its default member is read when the
' program runs, and the operator is applied to its value.
Private Sub SetDefaultMember(Answer As OperatorAnswer)
    Answer.ResultKind = KindVariant
    Answer.Method = MethodDefaultMember
End Sub

' Sets the rule of an operation on an Error value: it fails with error 13 when it runs.
Private Sub SetAlwaysFails(Answer As OperatorAnswer)
    Answer.ResultKind = KindVariant
    Answer.Method = MethodAlwaysFails
    Answer.AlwaysFails = ErrorTypeMismatch
End Sub

' The rule when an operand is Null and the other is a value. & treats Null as empty text;
' And, Or and Imp may give the other operand's value (Null And 0 is 0, Null Or 5 is 5,
' 0 Imp Null is True); every other operator gives Null. One measured exception: Null held
' in a Variant Like a typed Boolean fails with error 94.
Private Sub NullRule(ByVal Operation As OperatorId, ByVal LeftKind As ValueKind, ByVal LeftForm As OperandForm, _
        ByVal RightKind As ValueKind, ByVal RightForm As OperandForm, Answer As OperatorAnswer)
    Dim Other As ValueKind
    Other = LeftKind
    If Other = KindNull Then Other = RightKind
    Answer.ResultKind = KindNull
    Answer.Method = MethodNullPropagate
    If Other = KindNull Then Exit Sub
    If Operation = OperatorLike And LeftKind = KindNull And RightKind = KindBoolean And Not HeldInVariant(RightKind, RightForm) Then
        Answer.ResultKind = KindBoolean
        Answer.Method = MethodAlwaysFails
        Answer.AlwaysFails = ErrorInvalidNull
        Exit Sub
    End If
    Select Case Operation
    Case OperatorJoin
        Answer.ResultKind = KindString
        Answer.ConvertTo = KindString
        Answer.Method = MethodTextJoin
    Case OperatorAnd, OperatorOr, OperatorImp
        LogicalRule Other, Other, Answer
        Answer.Method = MethodNullLogical
        ' Null is held in a Variant: a result beyond 64 bits is a Double.
        If Answer.Wide64 Then Answer.Overflow = OverflowToDouble
    End Select
End Sub

' The rule for two operands of VB6 value kinds (or Empty), none of them Null.
Private Sub ValueRule(ByVal Operation As OperatorId, ByVal LeftKind As ValueKind, ByVal LeftForm As OperandForm, _
        ByVal RightKind As ValueKind, ByVal RightForm As OperandForm, ByVal Mode As CompareMode, Answer As OperatorAnswer)
    Select Case Operation
    Case OperatorAdd, OperatorSubtract, OperatorMultiply
        SetArithmetic ArithmeticKind(Operation, LeftKind, RightKind), Answer
        SetOverflow LeftKind, LeftForm, RightKind, RightForm, Answer
    Case OperatorDivide
        SetArithmetic DivideKind(LeftKind, RightKind), Answer
        SetOverflow LeftKind, LeftForm, RightKind, RightForm, Answer
        ' A divisor of 0 gives error 6, not 11, when either operand is held in a Variant
        ' (NUMBERS.md N2, "Operators on every kind"), except for a Decimal result, which
        ' always gives 11. Empty is always such a divisor of 0.
        If Answer.ResultKind <> KindDecimal And (HeldInVariant(LeftKind, LeftForm) Or HeldInVariant(RightKind, RightForm)) Then
            Answer.ZeroDivisorError = ErrorOverflow
        Else
            Answer.ZeroDivisorError = ErrorDivisionByZero
        End If
        If RightKind = KindEmpty Then Answer.AlwaysFails = Answer.ZeroDivisorError
    Case OperatorIntegerDivide, OperatorModulo
        If LeftKind = KindBoolean And RightKind = KindString And Not HeldInVariant(LeftKind, LeftForm) _
                And Not HeldInVariant(RightKind, RightForm) Then
            ' Measured: a declared Boolean \ or Mod a declared text reads the text as a
            ' Boolean and gives a Boolean (True \ "12" is True).
            Answer.ResultKind = KindBoolean
            Answer.ConvertTo = KindBoolean
            Answer.Method = MethodIntegerChecked64
        Else
            SetArithmetic IntegerDivideKind(LeftKind, RightKind), Answer
            ' A result beyond 64 bits with an operand in a Variant is a Double, also when
            ' an operand had a fraction (language-spec 3.11, the rule behind it).
            SetOverflow LeftKind, LeftForm, RightKind, RightForm, Answer
            ' A Single or Double (text is read as a Double) beyond 128 bits is worked on as
            ' its floating-point value (language-spec 3.11).
            Answer.FloatWhenBeyond128 = IsFloatSource(LeftKind) Or IsFloatSource(RightKind)
        End If
        Answer.ZeroDivisorError = ErrorDivisionByZero
        If RightKind = KindEmpty Then Answer.AlwaysFails = ErrorDivisionByZero
    Case OperatorPower
        Answer.ResultKind = KindDouble
        Answer.ConvertTo = KindDouble
        Answer.Method = MethodPower
    Case OperatorJoin
        Answer.ResultKind = KindString
        Answer.ConvertTo = KindString
        Answer.Method = MethodTextJoin
    Case OperatorEqual, OperatorNotEqual, OperatorLess, OperatorGreater, OperatorLessEqual, OperatorGreaterEqual
        CompareRule LeftKind, LeftForm, RightKind, RightForm, Mode, Answer
    Case OperatorLike
        Answer.ResultKind = KindBoolean
        Answer.ConvertTo = KindString
        Answer.Method = MethodTextLike
        Answer.TextMode = Mode
    Case OperatorAnd, OperatorOr, OperatorXor, OperatorEqv, OperatorImp
        LogicalRule LeftKind, RightKind, Answer
        ' A rounded value beyond 64 bits is carried in 128 bits, and so is the result
        ' (Not 1E+20); error 6 only beyond 128 bits (language-spec 3.11).
        If Answer.Wide64 Then SetOverflow LeftKind, LeftForm, RightKind, RightForm, Answer
    Case OperatorNot
        LogicalRule RightKind, RightKind, Answer
        If Answer.Wide64 Then SetOverflow KindNone, FormTyped, RightKind, RightForm, Answer
    Case OperatorNegate
        SetArithmetic NegateKind(RightKind), Answer
        SetOverflow KindNone, FormTyped, RightKind, RightForm, Answer
    End Select
End Sub

' Sets the method and the conversion of an arithmetic operation from the kind of its
' result.
Private Sub SetArithmetic(ByVal Kind As ValueKind, Answer As OperatorAnswer)
    Answer.ResultKind = Kind
    Select Case Kind
    Case KindByte, KindInteger, KindLong, KindLongLong
        Answer.Method = MethodIntegerChecked64
        Answer.ConvertTo = KindLongLong
        Answer.Wide64 = True
    Case KindSingle
        Answer.Method = MethodSingleIEEE
        Answer.ConvertTo = KindSingle
    Case KindDouble, KindDate
        ' A Date is worked on as the Double it is.
        Answer.Method = MethodDoubleIEEE
        Answer.ConvertTo = KindDouble
    Case KindCurrency
        Answer.Method = MethodCurrencyScaled
        Answer.ConvertTo = KindCurrency
    Case KindDecimal
        Answer.Method = MethodDecimalExact
        Answer.ConvertTo = KindDecimal
    Case KindString
        Answer.Method = MethodTextJoin
        Answer.ConvertTo = KindString
    End Select
End Sub

' Sets what a result that does not fit does (language-spec 3.10, 3.11, "The same rule for
' every kind"). A whole-number result beyond 64 bits becomes a Double when an operand is
' held in a Variant, and between typed values or constants goes on exactly in 128 bits.
' A Single, Date or Decimal result becomes a Double, and a Currency result a Decimal
' (then a Double), in every form: VB6 does so for Single and Date in a Variant (NUMBERS.md
' E9, "Operators on every kind") and gives error 6 elsewhere, which UBE drops. A Double
' result keeps error 6: no larger kind holds it.
Private Sub SetOverflow(ByVal LeftKind As ValueKind, ByVal LeftForm As OperandForm, ByVal RightKind As ValueKind, _
        ByVal RightForm As OperandForm, Answer As OperatorAnswer)
    Dim AnyHeld As Boolean
    AnyHeld = HeldInVariant(LeftKind, LeftForm) Or HeldInVariant(RightKind, RightForm)
    If Answer.Wide64 Then
        If AnyHeld Then Answer.Overflow = OverflowToDouble Else Answer.Overflow = OverflowExact128
        Exit Sub
    End If
    Select Case Answer.ResultKind
    Case KindSingle, KindDate, KindDecimal
        Answer.Overflow = OverflowToDouble
    Case KindCurrency
        Answer.Overflow = OverflowToDecimal
    Case Else
        Answer.Overflow = OverflowError
    End Select
End Sub

' The kind an operand takes in arithmetic: Boolean acts as Integer (NUMBERS.md E9) and
' LongPtr as LongLong (64-bit VBA).
Private Function ArithmeticBase(ByVal Kind As ValueKind) As ValueKind
    Select Case Kind
    Case KindBoolean
        ArithmeticBase = KindInteger
    Case KindLongPtr
        ArithmeticBase = KindLongLong
    Case Else
        ArithmeticBase = Kind
    End Select
End Function

' Tells whether a value of the kind is rounded from a floating-point value, so that it
' may lie beyond 128 bits: a Single, a Double, or text read as a Double.
Private Function IsFloatSource(ByVal Kind As ValueKind) As Boolean
    IsFloatSource = (Kind = KindSingle Or Kind = KindDouble Or Kind = KindString)
End Function

' Tells whether a kind is a whole number after ArithmeticBase.
Private Function IsWholeKind(ByVal Kind As ValueKind) As Boolean
    IsWholeKind = (Kind = KindByte Or Kind = KindInteger Or Kind = KindLong Or Kind = KindLongLong)
End Function

' The wider of two whole-number kinds, in the order Byte, Integer, Long, LongLong.
Private Function WiderWhole(ByVal A As ValueKind, ByVal B As ValueKind) As ValueKind
    If WholeRank(A) >= WholeRank(B) Then WiderWhole = A Else WiderWhole = B
End Function

' The place of a whole-number kind in the order Byte, Integer, Long, LongLong; 0 for
' any other kind.
Private Function WholeRank(ByVal Kind As ValueKind) As Long
    Select Case Kind
    Case KindByte
        WholeRank = 1
    Case KindInteger
        WholeRank = 2
    Case KindLong
        WholeRank = 3
    Case KindLongLong, KindLongPtr
        WholeRank = 4
    End Select
End Function

' The kind of the result of +, - and * on two VB6 values or Empty (NUMBERS.md E9 and
' "Operators on every kind"; EXPRESSIONS.md E10 for text).
Private Function ArithmeticKind(ByVal Operation As OperatorId, ByVal LeftKind As ValueKind, ByVal RightKind As ValueKind) As ValueKind
    Dim L As ValueKind
    Dim R As ValueKind
    L = ArithmeticBase(LeftKind)
    R = ArithmeticBase(RightKind)
    ' + joins two texts, and a text with Empty; any other use of text works on a Double.
    If L = KindString And (R = KindString Or R = KindEmpty) Or L = KindEmpty And R = KindString Then
        If Operation = OperatorAdd Then
            ArithmeticKind = KindString
            Exit Function
        End If
    End If
    If L = KindString Then L = KindDouble
    If R = KindString Then R = KindDouble
    If L = KindEmpty And R = KindEmpty Then
        ArithmeticKind = KindInteger
        Exit Function
    End If
    ' Empty takes the other operand's kind, except that Empty - Byte is an Integer (E9).
    If L = KindEmpty Then
        If Operation = OperatorSubtract And R = KindByte Then
            ArithmeticKind = KindInteger
            Exit Function
        End If
        L = R
    ElseIf R = KindEmpty Then
        R = L
    End If
    If L = KindDecimal Or R = KindDecimal Then
        ArithmeticKind = KindDecimal
    ElseIf L = KindDate Or R = KindDate Then
        ' Only two real Dates give a Double for -; Empty beside a Date is 0.
        If Operation = OperatorMultiply Or (Operation = OperatorSubtract And LeftKind = KindDate And RightKind = KindDate) Then
            ArithmeticKind = KindDouble
        Else
            ArithmeticKind = KindDate
        End If
    ElseIf L = KindCurrency Or R = KindCurrency Then
        ' Measured: + and - keep the Currency beside Single, Double and text; * gives a
        ' Double beside them.
        If Operation = OperatorMultiply And (L = KindSingle Or L = KindDouble Or R = KindSingle Or R = KindDouble) Then
            ArithmeticKind = KindDouble
        Else
            ArithmeticKind = KindCurrency
        End If
    Else
        ArithmeticKind = FloatOrWholeKind(L, R)
    End If
End Function

' The kind two operands share when neither is Decimal, Date, Currency, text or Empty: a
' Double beside anything is a Double; a Single beside Long or LongLong is a Double
' (NUMBERS.md E9), else a Single; two whole numbers give the wider.
Private Function FloatOrWholeKind(ByVal L As ValueKind, ByVal R As ValueKind) As ValueKind
    If L = KindDouble Or R = KindDouble Then
        FloatOrWholeKind = KindDouble
    ElseIf L = KindSingle Or R = KindSingle Then
        If L = KindLong Or L = KindLongLong Or R = KindLong Or R = KindLongLong Then
            FloatOrWholeKind = KindDouble
        Else
            FloatOrWholeKind = KindSingle
        End If
    Else
        FloatOrWholeKind = WiderWhole(L, R)
    End If
End Function

' The kind of the result of /: a Double, except a Single beside Byte, Integer, Boolean,
' Empty or Single, and Decimal beside anything. Currency gives a Double (measured,
' NUMBERS.md "Operators on every kind").
Private Function DivideKind(ByVal LeftKind As ValueKind, ByVal RightKind As ValueKind) As ValueKind
    Dim L As ValueKind
    Dim R As ValueKind
    L = NumberBase(LeftKind)
    R = NumberBase(RightKind)
    If L = KindDecimal Or R = KindDecimal Then
        DivideKind = KindDecimal
    ElseIf L = KindDate Or R = KindDate Or L = KindCurrency Or R = KindCurrency Then
        DivideKind = KindDouble
    ElseIf L = KindSingle Or R = KindSingle Or L = KindDouble Or R = KindDouble Then
        DivideKind = FloatOrWholeKind(L, R)
    Else
        DivideKind = KindDouble
    End If
End Function

' The kind an operand takes beside a number: ArithmeticBase, with text as Double and
' Empty as Integer.
Private Function NumberBase(ByVal Kind As ValueKind) As ValueKind
    NumberBase = ArithmeticBase(Kind)
    If NumberBase = KindString Then NumberBase = KindDouble
    If NumberBase = KindEmpty Then NumberBase = KindInteger
End Function

' The kind of the result of \ and Mod (NUMBERS.md E9, EXPRESSIONS.md E11): two whole
' numbers give the wider; a value with a fraction, text, Currency, Decimal or Date makes
' it a Long, or a LongLong beside a LongLong (conversion-table.md).
Private Function IntegerDivideKind(ByVal LeftKind As ValueKind, ByVal RightKind As ValueKind) As ValueKind
    Dim L As ValueKind
    Dim R As ValueKind
    L = NumberBase(LeftKind)
    R = NumberBase(RightKind)
    If IsWholeKind(L) And IsWholeKind(R) Then
        IntegerDivideKind = WiderWhole(L, R)
    ElseIf L = KindLongLong Or R = KindLongLong Then
        IntegerDivideKind = KindLongLong
    Else
        IntegerDivideKind = KindLong
    End If
End Function

' The kind of the result of the minus sign before one value (NUMBERS.md E9): Byte,
' Boolean and Empty give an Integer, text a Double, any other kind itself.
Private Function NegateKind(ByVal Kind As ValueKind) As ValueKind
    Select Case Kind
    Case KindByte, KindBoolean, KindEmpty
        NegateKind = KindInteger
    Case KindLongPtr
        NegateKind = KindLongLong
    Case KindString
        NegateKind = KindDouble
    Case Else
        NegateKind = Kind
    End Select
End Function

' Sets the rule of And, Or, Xor, Eqv, Imp and Not (Not passes its operand twice). Whole
' numbers keep their kind and are worked on at their width (Not of a Byte is a Byte,
' language-spec 3.11); two Booleans give a Boolean; Byte beside Boolean or Integer gives
' an Integer; Empty acts as an Integer (measured). A value with a fraction, text, Currency, Decimal or Date is rounded into
' 64 bits; the result is a Long (a LongLong beside a LongLong) and widens (language-spec
' 3.11, NUMBERS.md N6).
Private Sub LogicalRule(ByVal LeftKind As ValueKind, ByVal RightKind As ValueKind, Answer As OperatorAnswer)
    Dim L As ValueKind
    Dim R As ValueKind
    L = LeftKind
    R = RightKind
    If L = KindLongPtr Then L = KindLongLong
    If R = KindLongPtr Then R = KindLongLong
    ' Empty acts as an Integer (measured: Empty And Byte is an Integer).
    If L = KindEmpty Then L = KindInteger
    If R = KindEmpty Then R = KindInteger
    Answer.Method = MethodBitwise
    If L = KindBoolean And R = KindBoolean Then
        Answer.ResultKind = KindBoolean
        Answer.ConvertTo = KindBoolean
    ElseIf IsWholeKind(ArithmeticBase(L)) And IsWholeKind(ArithmeticBase(R)) Then
        Answer.ResultKind = WiderWhole(ArithmeticBase(L), ArithmeticBase(R))
        Answer.ConvertTo = Answer.ResultKind
    Else
        If L = KindLongLong Or R = KindLongLong Then
            Answer.ResultKind = KindLongLong
        Else
            Answer.ResultKind = KindLong
        End If
        Answer.ConvertTo = KindLongLong
        Answer.Wide64 = True
    End If
End Sub

' Sets the rule of =, <>, <, >, <= and >= on two VB6 values or Empty, by the five rules
' of NUMBERS.md N3: two texts are compared as text; Empty beside text is ""; a Variant
' beside a declared text is compared as text (rule 1); a text in a Variant beside a
' declared number is compared as a number when it is one (rule 2); a number and a text,
' both in Variants, put the number first (rule 3); a declared text beside a declared
' number is read as a number (rule 5, error 13 when it is none). Beside a Boolean, text
' is read as a Boolean (rules 2 and 5), and in rule 1 a Boolean becomes the regional
' word for True or False ("Sand" on a Danish machine, where CStr(True) is "True"):
' measured in NUMBERS.md "A Boolean beside text".
Private Sub CompareRule(ByVal LeftKind As ValueKind, ByVal LeftForm As OperandForm, ByVal RightKind As ValueKind, _
        ByVal RightForm As OperandForm, ByVal Mode As CompareMode, Answer As OperatorAnswer)
    Dim Other As ValueKind
    Dim TextHeld As Boolean
    Dim OtherHeld As Boolean
    Answer.ResultKind = KindBoolean
    If LeftKind = KindString And RightKind = KindString Then
        SetTextCompare Mode, Answer
        Exit Sub
    End If
    If LeftKind <> KindString And RightKind <> KindString Then
        Answer.Method = MethodNumericCompare
        Answer.ConvertTo = CompareKind(LeftKind, RightKind)
        Exit Sub
    End If
    If LeftKind = KindString Then
        Other = RightKind
        TextHeld = HeldInVariant(LeftKind, LeftForm)
        OtherHeld = HeldInVariant(RightKind, RightForm)
    Else
        Other = LeftKind
        TextHeld = HeldInVariant(RightKind, RightForm)
        OtherHeld = HeldInVariant(LeftKind, LeftForm)
    End If
    If Other = KindEmpty Then
        SetTextCompare Mode, Answer
    ElseIf TextHeld And OtherHeld Then
        Answer.Method = MethodCompareNumberBeforeText
    ElseIf OtherHeld Then
        SetTextCompare Mode, Answer
        If Other = KindBoolean Then Answer.Method = MethodTextCompareLocalBoolean
    ElseIf TextHeld Then
        If Other = KindBoolean Then
            Answer.Method = MethodCompareTextAsLocalBoolean
            Answer.ConvertTo = KindBoolean
        Else
            Answer.Method = MethodCompareTextAsNumber
            Answer.ConvertTo = KindDouble
        End If
    ElseIf Other = KindDate Or Other = KindBoolean Then
        ' A declared text beside a declared Date is read as a date (VB6 documentation),
        ' beside a declared Boolean as a Boolean (measured).
        Answer.Method = MethodNumericCompare
        Answer.ConvertTo = Other
    Else
        Answer.Method = MethodNumericCompare
        Answer.ConvertTo = CompareKind(KindDouble, Other)
    End If
End Sub

' Sets a comparison of text by the compare mode.
Private Sub SetTextCompare(ByVal Mode As CompareMode, Answer As OperatorAnswer)
    Answer.Method = MethodTextCompare
    Answer.ConvertTo = KindString
    Answer.TextMode = Mode
End Sub

' The kind two numbers are compared in: Decimal beside anything; Currency beside whole
' numbers and Currency; a Date as the Double it is; otherwise as in arithmetic, with
' every pair of whole numbers compared in 64 bits.
Private Function CompareKind(ByVal LeftKind As ValueKind, ByVal RightKind As ValueKind) As ValueKind
    Dim L As ValueKind
    Dim R As ValueKind
    L = NumberBase(LeftKind)
    R = NumberBase(RightKind)
    If L = KindDecimal Or R = KindDecimal Then
        CompareKind = KindDecimal
    ElseIf L = KindCurrency Or R = KindCurrency Then
        If L = KindSingle Or L = KindDouble Or L = KindDate Or R = KindSingle Or R = KindDouble Or R = KindDate Then
            CompareKind = KindDouble
        Else
            CompareKind = KindCurrency
        End If
    ElseIf L = KindDate Or R = KindDate Then
        CompareKind = KindDouble
    ElseIf (LeftKind = KindBoolean And RightKind = KindByte) Or (LeftKind = KindByte And RightKind = KindBoolean) Then
        ' Measured: a Boolean beside a Byte is compared as a Byte, True as 255 (True > 7).
        CompareKind = KindByte
    Else
        CompareKind = FloatOrWholeKind(L, R)
        If IsWholeKind(CompareKind) Then CompareKind = KindLongLong
    End If
End Function

' The rule for converting a value of one kind to another: allowed when the program is
' built or not, how, and which errors it can raise when it runs.
Public Function ConversionRule(ByVal FromKind As ValueKind, ByVal TargetKind As ValueKind) As ConversionAnswer
    Dim Answer As ConversionAnswer
    Answer.Allowed = True
    If FromKind < KindNone Or FromKind > LastValueKind Or TargetKind < KindNone Or TargetKind > LastValueKind Then
        Refuse ErrorTypeMismatch, Answer
    ElseIf FromKind = KindError Or TargetKind = KindError Then
        Answer.Method = ConvertUnknown
    ElseIf FromKind = KindNone Or TargetKind = KindNone Then
        Refuse ErrorTypeMismatch, Answer
    ElseIf TargetKind = KindEmpty Or TargetKind = KindNull Or TargetKind = KindErrorValue Then
        ' Only a Variant holds these; nothing is converted to them.
        If FromKind = TargetKind Then Answer.Method = ConvertSame Else Refuse ErrorTypeMismatch, Answer
    ElseIf TargetKind = KindVariant Then
        If FromKind = KindVariant Then Answer.Method = ConvertSame Else Answer.Method = ConvertToVariant
    ElseIf FromKind = KindErrorValue Or FromKind = KindNull Or FromKind = KindEmpty Then
        VariantOnlyConversion FromKind, TargetKind, Answer
    ElseIf FromKind = KindVariant Or FromKind = KindObject Then
        DynamicConversion FromKind, TargetKind, Answer
    ElseIf TargetKind = KindObject Then
        ' VB6 refuses Set o = 5 and Set o = Text with "Type mismatch" (measured).
        Refuse ErrorTypeMismatch, Answer
    Else
        ValueConversion FromKind, TargetKind, Answer
    End If
    ConversionRule = Answer
End Function

' Marks a conversion as refused when the program is built, with the error VB6 reports.
Private Sub Refuse(ByVal BuildError As Long, Answer As ConversionAnswer)
    Answer.Allowed = False
    Answer.BuildError = BuildError
    Answer.Method = ConvertRefused
End Sub

' Marks a conversion as one that always fails with the error when it runs.
Private Sub FailAlways(ByVal RunError As Long, ByVal Flag As RunErrorFlags, Answer As ConversionAnswer)
    Answer.Method = ConvertAlwaysFails
    Answer.AlwaysFails = RunError
    Answer.Errors = Flag
End Sub

' The conversion of Empty, Null or an Error value, which only a Variant holds, to a kind
' other than Variant: none of them is an object (error 424); Null is error 94 (lang-doc
' conversion-table.md, "Error numbers"); an Error value is a type mismatch; Empty becomes
' the target's zero.
Private Sub VariantOnlyConversion(ByVal FromKind As ValueKind, ByVal TargetKind As ValueKind, Answer As ConversionAnswer)
    If TargetKind = KindObject Then
        FailAlways ErrorObjectRequired, RunErrorObjectRequired, Answer
    ElseIf FromKind = KindNull Then
        FailAlways ErrorInvalidNull, RunErrorInvalidNull, Answer
    ElseIf FromKind = KindErrorValue Then
        FailAlways ErrorTypeMismatch, RunErrorTypeMismatch, Answer
    Else
        Answer.Method = ConvertEmpty
    End If
End Sub

' The conversion of a declared Variant or of an object to another kind, decided when the
' program runs (all measured, NUMBERS.md "Conversions not measured before"). A Variant
' given to an object must hold one (error 424); an object given to an object may be of
' another class (error 13). Otherwise the value (an object's default member: 91 for
' Nothing, 438 without one) may be Null (94), an Error value or text that is not a number
' (13), or too large for the target (6; not for text).
Private Sub DynamicConversion(ByVal FromKind As ValueKind, ByVal TargetKind As ValueKind, Answer As ConversionAnswer)
    If TargetKind = KindObject Then
        If FromKind = KindObject Then
            Answer.Method = ConvertObjectReference
            Answer.Errors = RunErrorTypeMismatch
        Else
            Answer.Method = ConvertFromVariant
            Answer.Errors = RunErrorObjectRequired
        End If
        Exit Sub
    End If
    If FromKind = KindObject Then Answer.Method = ConvertDefaultMember Else Answer.Method = ConvertFromVariant
    Answer.Errors = RunErrorTypeMismatch Or RunErrorInvalidNull Or RunErrorObjectVariable Or RunErrorNoDefaultMember
    If TargetKind <> KindString Then Answer.Errors = Answer.Errors Or RunErrorOverflow
End Sub

' The conversion between two VB6 value kinds (Boolean to String). Text is read with
' errors 13 and 6; a value that may not fit the target is error 6; values with a
' fraction are rounded to even into whole numbers.
Private Sub ValueConversion(ByVal FromKind As ValueKind, ByVal TargetKind As ValueKind, Answer As ConversionAnswer)
    If FromKind = TargetKind Then
        Answer.Method = ConvertSame
    ElseIf TargetKind = KindString Then
        Answer.Method = ConvertFormatText
    ElseIf FromKind = KindString Then
        ' Measured: CBool("abc") is error 13 and CBool("1e400") error 6, as for numbers.
        Answer.Method = ConvertParseText
        Answer.Errors = RunErrorTypeMismatch Or RunErrorOverflow
    ElseIf TargetKind = KindBoolean Then
        Answer.Method = ConvertToBoolean
    ElseIf FromKind = KindBoolean Then
        Answer.Method = ConvertFromBoolean
    ElseIf WholeRank(TargetKind) > 0 Then
        WholeConversion FromKind, TargetKind, Answer
    Else
        NumberConversion FromKind, TargetKind, Answer
    End If
End Sub

' The conversion of a number to a whole-number kind (Byte, Integer, Long, LongLong,
' LongPtr): exact when every value fits, else checked (error 6); values with a fraction
' are rounded to even, and only Currency and Date always fit LongLong (and Date Long).
Private Sub WholeConversion(ByVal FromKind As ValueKind, ByVal TargetKind As ValueKind, Answer As ConversionAnswer)
    If WholeRank(FromKind) > 0 Then
        If WholeRank(FromKind) <= WholeRank(TargetKind) Then
            Answer.Method = ConvertExact
        Else
            Answer.Method = ConvertRangeChecked
            Answer.Errors = RunErrorOverflow
        End If
        Exit Sub
    End If
    Answer.Method = ConvertRoundToEven
    If FromKind = KindDate And WholeRank(TargetKind) >= WholeRank(KindLong) Then Exit Sub
    If FromKind = KindCurrency And WholeRank(TargetKind) = WholeRank(KindLongLong) Then Exit Sub
    Answer.Errors = RunErrorOverflow
End Sub

' The conversion of a number to Single, Double, Currency, Decimal or Date. Error 6 where
' a value of the source can lie outside the target's range: Double to Single (NUMBERS.md
' N4); LongLong, Single, Double and Decimal to Currency; Single and Double to Decimal;
' anything wider than Integer to Date, where a Decimal gives 13 instead. The ranges are
' measured (NUMBERS.md "Conversions not measured before").
Private Sub NumberConversion(ByVal FromKind As ValueKind, ByVal TargetKind As ValueKind, Answer As ConversionAnswer)
    Select Case TargetKind
    Case KindSingle
        Answer.Method = ConvertFloatRound
        If FromKind = KindDouble Then Answer.Errors = RunErrorOverflow
    Case KindDouble
        Select Case FromKind
        Case KindByte, KindInteger, KindLong, KindSingle, KindDate
            Answer.Method = ConvertExact
        Case Else
            Answer.Method = ConvertFloatRound
        End Select
    Case KindCurrency
        Answer.Method = ConvertScaled
        Select Case FromKind
        Case KindLongLong, KindLongPtr, KindSingle, KindDouble, KindDecimal
            Answer.Errors = RunErrorOverflow
        End Select
    Case KindDecimal
        Answer.Method = ConvertToDecimal
        If FromKind = KindSingle Or FromKind = KindDouble Then Answer.Errors = RunErrorOverflow
    Case KindDate
        ' Measured: a Decimal outside the range of a Date is error 13, not 6.
        Answer.Method = ConvertToDate
        If FromKind = KindDecimal Then
            Answer.Errors = RunErrorTypeMismatch
        ElseIf FromKind <> KindByte And FromKind <> KindInteger Then
            Answer.Errors = RunErrorOverflow
        End If
    End Select
End Sub

' The kind a widened whole-number result takes where no variable gives it a kind
' (Target-Design 6.8): Kind when the value fits it, else the next wider of Byte,
' Integer, Long and LongLong that holds it. Other kinds are returned as they are.
Public Function NarrowestKind(Value As Whole, ByVal Kind As ValueKind) As ValueKind
    Dim Rank As Long
    Rank = WholeRank(Kind)
    If Rank = 0 Then
        NarrowestKind = Kind
    ElseIf Rank <= 1 And WholeBetween(Value, 0, 255) Then
        NarrowestKind = KindByte
    ElseIf Rank <= 2 And WholeBetween(Value, -32768, 32767) Then
        NarrowestKind = KindInteger
    ElseIf Rank <= 3 And WholeBetween(Value, -2147483647 - 1, 2147483647) Then
        NarrowestKind = KindLong
    Else
        NarrowestKind = KindLongLong
    End If
End Function

' Tells whether a whole number lies from Low to High.
Private Function WholeBetween(Value As Whole, ByVal Low As Long, ByVal High As Long) As Boolean
    Dim Bound As Whole
    Bound = WholeFromLong(Low)
    If WholeCompare(Value, Bound) < 0 Then Exit Function
    Bound = WholeFromLong(High)
    WholeBetween = (WholeCompare(Value, Bound) <= 0)
End Function
