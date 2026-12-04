Attribute VB_Name = "VariantOperators"
' The operators of the language on a Variant. What a Variant holds is known only when the statement
' runs, so the compiler calls Binary or Unary here wherever one side of an operator is a Variant.
'
' The kind of each result is the one Visual Basic 6 gives, with the one difference the language
' makes for every whole number: +, -, *, \, Mod and the minus sign work as a Long where Visual
' Basic works as a Byte or an Integer. A Long result that does not fit a Long is a Double, as in
' Visual Basic; a LongLong result that does not fit is error 6.
'
' Null beside another value gives Null, with the exceptions Visual Basic 6 makes: & takes Null as
' the empty text unless both sides are Null, and And, Or and Imp give the result that is certain
' whatever Null stands for (0 And Null is 0). A result that is Null is the Null that was handed in,
' so nothing here has to make one.
'
' A procedure without a handler skips a statement that fails, so each procedure here that can fail
' has a handler that passes the error on.

' The operators, as the compiler numbers them in ExpressionBinder.VariantOperatorCode.
Private Const OperatorAdd As Long = 1
Private Const OperatorSubtract As Long = 2
Private Const OperatorMultiply As Long = 3
Private Const OperatorDivide As Long = 4
Private Const OperatorWholeDivide As Long = 5
Private Const OperatorRemainder As Long = 6
Private Const OperatorPower As Long = 7
Private Const OperatorJoin As Long = 8
Private Const OperatorEqual As Long = 9
Private Const OperatorNotEqual As Long = 10
Private Const OperatorLess As Long = 11
Private Const OperatorGreater As Long = 12
Private Const OperatorLessEqual As Long = 13
Private Const OperatorGreaterEqual As Long = 14
Private Const OperatorAnd As Long = 15
Private Const OperatorOr As Long = 16
Private Const OperatorXor As Long = 17
Private Const OperatorEqv As Long = 18
Private Const OperatorImp As Long = 19
Private Const OperatorMinus As Long = 1
Private Const OperatorNot As Long = 2

' What a Variant holds, as VariantPrimitives.GetTag tells it.
Private Const KindEmpty As Long = 0
Private Const KindNull As Long = 1
Private Const KindInteger As Long = 2
Private Const KindLong As Long = 3
Private Const KindSingle As Long = 4
Private Const KindDouble As Long = 5
Private Const KindString As Long = 8
Private Const KindBoolean As Long = 11
Private Const KindByte As Long = 17
Private Const KindLongLong As Long = 20

' How wide a kind is in arithmetic. A text is read as a Double. A Variant that holds nothing is a
' zero, and it, a Boolean, a Byte and an Integer are the narrow kinds. NotANumber is everything
' arithmetic cannot use: an object and a value of a Type.
Private Const NotANumber As Long = 0
Private Const WidthNarrow As Long = 1
Private Const WidthLong As Long = 2
Private Const WidthLongLong As Long = 3
Private Const WidthSingle As Long = 4
Private Const WidthDouble As Long = 5

Private Const Overflow As Long = 6
Private Const TypeMismatch As Long = 13

' The limits of a Long.
Private Const LongLowest As LongLong = -2147483648&&
Private Const LongHighest As LongLong = 2147483647&&

Private Function WidthOf(ByVal Kind As Long) As Long
    If Kind = KindEmpty Or Kind = KindBoolean Or Kind = KindByte Or Kind = KindInteger Then WidthOf = WidthNarrow
    If Kind = KindLong Then WidthOf = WidthLong
    If Kind = KindLongLong Then WidthOf = WidthLongLong
    If Kind = KindSingle Then WidthOf = WidthSingle
    If Kind = KindDouble Or Kind = KindString Then WidthOf = WidthDouble
End Function

' A value as text, as an assignment to a String writes it. A Variant that holds nothing or Null is
' the empty text.
Private Function AsText(ByVal Value As Variant) As String
    Dim Kind As Long
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Value)
    If Kind <> KindEmpty And Kind <> KindNull Then AsText = Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The two values as one text. Two Nulls give Null.
Private Function Joined(ByVal Left As Variant, ByVal Right As Variant) As Variant
    Dim Whole As String
    On Error GoTo Failed
    If VariantPrimitives.GetTag(Left) = KindNull And VariantPrimitives.GetTag(Right) = KindNull Then
        Joined = Left
        Exit Function
    End If
    Whole = AsText(Left) & AsText(Right)
    Joined = Whole
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether the plus sign joins the two values: both are texts, or one is a text and the other
' holds nothing.
Private Function PlusJoins(ByVal LeftKind As Long, ByVal RightKind As Long) As Boolean
    If LeftKind = KindString Then PlusJoins = RightKind = KindString Or RightKind = KindEmpty
    If LeftKind = KindEmpty Then PlusJoins = RightKind = KindString
End Function

' A comparison. Two texts are compared as texts, and a Variant that holds nothing beside a text is
' the empty text. A number is always below a text: the text is not read as a number. Everything
' else is compared as numbers. With Null on one side the answer is Null.
Private Function Compared(ByVal Operator As Long, ByVal Left As Variant, ByVal Right As Variant) As Variant
    Dim LeftKind As Long
    Dim RightKind As Long
    Dim Order As Long
    Dim LeftAmount As Double
    Dim RightAmount As Double
    Dim LeftWhole As LongLong
    Dim RightWhole As LongLong
    Dim Result As Boolean
    On Error GoTo Failed
    LeftKind = VariantPrimitives.GetTag(Left)
    RightKind = VariantPrimitives.GetTag(Right)
    If LeftKind = KindNull Then
        Compared = Left
        Exit Function
    End If
    If RightKind = KindNull Then
        Compared = Right
        Exit Function
    End If
    If LeftKind = KindString Or RightKind = KindString Then
        If PlusJoins(LeftKind, RightKind) Then
            Order = Text.CompareBinary(AsText(Left), AsText(Right))
        ElseIf LeftKind = KindString Then
            If WidthOf(RightKind) = NotANumber Then Err.Raise TypeMismatch
            Order = 1
        Else
            If WidthOf(LeftKind) = NotANumber Then Err.Raise TypeMismatch
            Order = -1
        End If
    Else
        If WidthOf(LeftKind) = NotANumber Or WidthOf(RightKind) = NotANumber Then Err.Raise TypeMismatch
        If WidthOf(LeftKind) >= WidthSingle Or WidthOf(RightKind) >= WidthSingle Then
            LeftAmount = Left
            RightAmount = Right
            If LeftAmount < RightAmount Then Order = -1
            If LeftAmount > RightAmount Then Order = 1
        Else
            LeftWhole = Left
            RightWhole = Right
            ' Beside a Byte a Boolean is compared as a Byte, so True is 255 there.
            If LeftKind = KindBoolean And RightKind = KindByte Then LeftWhole = LeftWhole And 255
            If LeftKind = KindByte And RightKind = KindBoolean Then RightWhole = RightWhole And 255
            If LeftWhole < RightWhole Then Order = -1
            If LeftWhole > RightWhole Then Order = 1
        End If
    End If
    If Operator = OperatorEqual Then
        Result = Order = 0
    ElseIf Operator = OperatorNotEqual Then
        Result = Order <> 0
    ElseIf Operator = OperatorLess Then
        Result = Order < 0
    ElseIf Operator = OperatorGreater Then
        Result = Order > 0
    ElseIf Operator = OperatorLessEqual Then
        Result = Order <= 0
    Else
        Result = Order >= 0
    End If
    Compared = Result
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' And, Or, Xor, Eqv and Imp on the bits of two whole numbers.
Private Function Combined(ByVal Operator As Long, ByVal First As LongLong, ByVal Second As LongLong) As LongLong
    Dim Both As LongLong
    Dim Either As LongLong
    Dim Differing As LongLong
    Both = First And Second
    Either = First Or Second
    Differing = Not Both
    Differing = Either And Differing
    If Operator = OperatorAnd Then
        Combined = Both
    ElseIf Operator = OperatorOr Then
        Combined = Either
    ElseIf Operator = OperatorXor Then
        Combined = Differing
    ElseIf Operator = OperatorEqv Then
        Combined = Not Differing
    Else
        Both = Not First
        Combined = Both Or Second
    End If
End Function

' And, Or, Xor, Eqv and Imp. Two Booleans give a Boolean and two Bytes a Byte; two narrow kinds give
' an Integer; with a LongLong the result is a LongLong; everything else works as a Long, and a
' value with a fraction or a text is made a Long first.
Private Function Logical(ByVal Operator As Long, ByVal Left As Variant, ByVal Right As Variant) As Variant
    Dim LeftKind As Long
    Dim RightKind As Long
    Dim LeftWidth As Long
    Dim RightWidth As Long
    Dim First As LongLong
    Dim Second As LongLong
    Dim Bits As LongLong
    Dim LeftLong As Long
    Dim RightLong As Long
    Dim AsBoolean As Boolean
    Dim AsByte As Byte
    Dim AsInteger As Integer
    Dim AsLong As Long
    On Error GoTo Failed
    LeftKind = VariantPrimitives.GetTag(Left)
    RightKind = VariantPrimitives.GetTag(Right)
    If LeftKind = KindNull Or RightKind = KindNull Then
        Logical = LogicalBesideNull(Operator, Left, Right)
        Exit Function
    End If
    LeftWidth = WidthOf(LeftKind)
    RightWidth = WidthOf(RightKind)
    If LeftWidth = NotANumber Or RightWidth = NotANumber Then Err.Raise TypeMismatch
    If LeftWidth = WidthLongLong Or RightWidth = WidthLongLong Then
        First = Left
        Second = Right
        Bits = Combined(Operator, First, Second)
        Logical = Bits
        Exit Function
    End If
    LeftLong = Left
    RightLong = Right
    First = LeftLong
    Second = RightLong
    Bits = Combined(Operator, First, Second)
    If LeftKind = KindBoolean And RightKind = KindBoolean Then
        AsBoolean = Bits <> 0
        Logical = AsBoolean
    ElseIf LeftKind = KindByte And RightKind = KindByte Then
        AsByte = Bits And 255
        Logical = AsByte
    ElseIf LeftWidth = WidthNarrow And RightWidth = WidthNarrow Then
        AsInteger = Bits
        Logical = AsInteger
    Else
        AsLong = Bits
        Logical = AsLong
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' And, Or, Xor, Eqv and Imp with Null on one side or on both. The result is Null unless it is the
' same whatever Null stands for: a zero And Null is that zero, a value that is not zero Or Null is
' that value, and Imp is Or with the first value inverted. The value that is known takes the kind
' it would have beside a value of its own kind, and is checked as there.
Private Function LogicalBesideNull(ByVal Operator As Long, ByVal Left As Variant, ByVal Right As Variant) As Variant
    Dim Known As Variant
    Dim Whole As LongLong
    On Error GoTo Failed
    If VariantPrimitives.GetTag(Left) = KindNull Then
        LogicalBesideNull = Left
        If VariantPrimitives.GetTag(Right) = KindNull Then Exit Function
        Known = Logical(OperatorOr, Right, Right)
    Else
        LogicalBesideNull = Right
        If Operator = OperatorImp Then
            Known = Inverted(Left)
        Else
            Known = Logical(OperatorOr, Left, Left)
        End If
    End If
    Whole = Known
    If Operator = OperatorAnd Then
        If Whole = 0 Then LogicalBesideNull = Known
    ElseIf Operator = OperatorOr Or Operator = OperatorImp Then
        If Whole <> 0 Then LogicalBesideNull = Known
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A whole result of two numbers that are no wider than a Long: a Long when it fits one, and a
' Double otherwise.
Private Function LongOrDouble(ByVal Whole As LongLong) As Variant
    Dim AsLong As Long
    Dim AsDouble As Double
    On Error GoTo Failed
    If Whole >= LongLowest And Whole <= LongHighest Then
        AsLong = Whole
        LongOrDouble = AsLong
    Else
        AsDouble = Whole
        LongOrDouble = AsDouble
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' +, - and * on two whole numbers. The two are no wider than a Long unless Wide is set, so only a
' LongLong can be too large here, which is error 6.
Private Function WholeResult(ByVal Operator As Long, ByVal Left As Variant, ByVal Right As Variant, ByVal Wide As Boolean) As Variant
    Dim First As LongLong
    Dim Second As LongLong
    Dim Result As LongLong
    On Error GoTo Failed
    First = Left
    Second = Right
    If Operator = OperatorAdd Then
        Result = First + Second
    ElseIf Operator = OperatorSubtract Then
        Result = First - Second
    Else
        Result = First * Second
    End If
    If Wide Then
        WholeResult = Result
    Else
        WholeResult = LongOrDouble(Result)
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' \ and Mod. Both values are made whole numbers first, a Long unless one is a LongLong, and the
' result is of that kind. Error 11 when the second is zero.
Private Function WholeQuotient(ByVal Operator As Long, ByVal Left As Variant, ByVal Right As Variant, ByVal Wide As Boolean) As Variant
    Dim First As LongLong
    Dim Second As LongLong
    Dim Result As LongLong
    Dim LeftLong As Long
    Dim RightLong As Long
    Dim AsLong As Long
    On Error GoTo Failed
    If Wide Then
        First = Left
        Second = Right
    Else
        LeftLong = Left
        RightLong = Right
        First = LeftLong
        Second = RightLong
    End If
    If Operator = OperatorWholeDivide Then
        Result = First \ Second
    Else
        Result = First Mod Second
    End If
    If Wide Then
        WholeQuotient = Result
    Else
        AsLong = Result
        WholeQuotient = AsLong
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' +, -, * and / on two numbers as Doubles. Dividing by zero is error 6 here, as Visual Basic 6
' reports it for a Variant, where \ and Mod report error 11.
Private Function DoubleResult(ByVal Operator As Long, ByVal Left As Variant, ByVal Right As Variant) As Variant
    Dim First As Double
    Dim Second As Double
    Dim Result As Double
    On Error GoTo Failed
    First = Left
    Second = Right
    If Operator = OperatorDivide And Second = 0 Then Err.Raise Overflow
    If Operator = OperatorAdd Then
        Result = First + Second
    ElseIf Operator = OperatorSubtract Then
        Result = First - Second
    ElseIf Operator = OperatorMultiply Then
        Result = First * Second
    Else
        Result = First / Second
    End If
    DoubleResult = Result
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' +, -, * and / on two numbers as Singles. False when that fails, which the caller answers by
' working as a Double: a result too large for a Single is a Double, and whatever else went wrong
' goes wrong there again.
Private Function TrySingleResult(ByVal Operator As Long, ByVal Left As Variant, ByVal Right As Variant, ByRef Result As Single) As Boolean
    Dim First As Single
    Dim Second As Single
    On Error GoTo Failed
    First = Left
    Second = Right
    If Operator = OperatorAdd Then
        Result = First + Second
    ElseIf Operator = OperatorSubtract Then
        Result = First - Second
    ElseIf Operator = OperatorMultiply Then
        Result = First * Second
    Else
        Result = First / Second
    End If
    TrySingleResult = True
    Exit Function
Failed:
    TrySingleResult = False
End Function

' The first number raised to the second, as a Double.
Private Function Raised(ByVal Left As Variant, ByVal Right As Variant) As Variant
    Dim Base As Double
    Dim Power As Double
    Dim Result As Double
    Dim BaseBits As LongLong
    Dim PowerBits As LongLong
    Dim ResultBits As LongLong
    On Error GoTo Failed
    Base = Left
    Power = Right
    Call FloatPrimitives.TryToBits(Base, FloatFormats.DoubleBitWidth, BaseBits)
    Call FloatPrimitives.TryToBits(Power, FloatFormats.DoubleBitWidth, PowerBits)
    ResultBits = BinaryFloatPower.Evaluate(BaseBits, PowerBits)
    Call FloatPrimitives.TryFromBits(ResultBits, FloatFormats.DoubleBitWidth, Result)
    Raised = Result
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Checks the value that stands beside Null in arithmetic: the result is Null, but a value that is
' not a number is still error 13. Only the plus sign takes any text there, as Visual Basic 6 does.
Private Sub CheckBesideNull(ByVal Operator As Long, ByVal Value As Variant, ByVal Kind As Long)
    Dim Amount As Double
    On Error GoTo Failed
    If WidthOf(Kind) = NotANumber Then Err.Raise TypeMismatch
    If Kind = KindString And Operator <> OperatorAdd Then Amount = Value
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' +, -, *, /, \, Mod and ^. The kind of the result follows the wider of the two values; a Single
' beside a Long or a LongLong works as a Double, and so does / on two whole numbers. With Null on
' one side the result is Null.
Private Function Arithmetic(ByVal Operator As Long, ByVal Left As Variant, ByVal Right As Variant) As Variant
    Dim LeftWidth As Long
    Dim RightWidth As Long
    Dim Widest As Long
    Dim Small As Single
    Dim LeftKind As Long
    Dim RightKind As Long
    On Error GoTo Failed
    LeftKind = VariantPrimitives.GetTag(Left)
    RightKind = VariantPrimitives.GetTag(Right)
    If LeftKind = KindNull Then
        If RightKind <> KindNull Then CheckBesideNull Operator, Right, RightKind
        Arithmetic = Left
        Exit Function
    End If
    If RightKind = KindNull Then
        CheckBesideNull Operator, Left, LeftKind
        Arithmetic = Right
        Exit Function
    End If
    LeftWidth = WidthOf(LeftKind)
    RightWidth = WidthOf(RightKind)
    If LeftWidth = NotANumber Or RightWidth = NotANumber Then Err.Raise TypeMismatch
    If Operator = OperatorPower Then
        Arithmetic = Raised(Left, Right)
        Exit Function
    End If
    If Operator = OperatorWholeDivide Or Operator = OperatorRemainder Then
        Arithmetic = WholeQuotient(Operator, Left, Right, LeftWidth = WidthLongLong Or RightWidth = WidthLongLong)
        Exit Function
    End If
    Widest = LeftWidth
    If RightWidth > Widest Then Widest = RightWidth
    If Widest = WidthSingle Then
        If LeftWidth = WidthLong Or LeftWidth = WidthLongLong Or RightWidth = WidthLong Or RightWidth = WidthLongLong Then Widest = WidthDouble
    End If
    If Operator = OperatorDivide And Widest < WidthSingle Then Widest = WidthDouble
    If Widest = WidthSingle Then
        If TrySingleResult(Operator, Left, Right, Small) Then
            Arithmetic = Small
            Exit Function
        End If
        Widest = WidthDouble
    End If
    If Widest = WidthDouble Then
        Arithmetic = DoubleResult(Operator, Left, Right)
    Else
        Arithmetic = WholeResult(Operator, Left, Right, Widest = WidthLongLong)
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' What an operator between two values gives. Operator is one of the numbers at the top of this
' module.
Public Function Binary(ByVal Operator As Long, ByVal Left As Variant, ByVal Right As Variant) As Variant
    On Error GoTo Failed
    If Operator = OperatorJoin Then
        Binary = Joined(Left, Right)
    ElseIf Operator >= OperatorAnd Then
        Binary = Logical(Operator, Left, Right)
    ElseIf Operator >= OperatorEqual Then
        Binary = Compared(Operator, Left, Right)
    ElseIf Operator = OperatorAdd And PlusJoins(VariantPrimitives.GetTag(Left), VariantPrimitives.GetTag(Right)) Then
        Binary = Joined(Left, Right)
    Else
        Binary = Arithmetic(Operator, Left, Right)
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The opposite of a number. A narrow kind and a Long give a Long, or a Double when the result does
' not fit one; a text is read as a Double.
Private Function Opposite(ByVal Value As Variant) As Variant
    Dim Widest As Long
    Dim Whole As LongLong
    Dim Small As Single
    Dim Amount As Double
    On Error GoTo Failed
    Widest = WidthOf(VariantPrimitives.GetTag(Value))
    If Widest = NotANumber Then Err.Raise TypeMismatch
    If Widest = WidthDouble Then
        Amount = Value
        Amount = -Amount
        Opposite = Amount
    ElseIf Widest = WidthSingle Then
        Small = Value
        Small = -Small
        Opposite = Small
    Else
        Whole = Value
        Whole = -Whole
        If Widest = WidthLongLong Then
            Opposite = Whole
        Else
            Opposite = LongOrDouble(Whole)
        End If
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Not. A Boolean, a Byte, an Integer, a Long and a LongLong keep their kind, and a Variant that
' holds nothing gives an Integer; a value with a fraction and a text are made a Long first.
Private Function Inverted(ByVal Value As Variant) As Variant
    Dim Kind As Long
    Dim Whole As LongLong
    Dim AsBoolean As Boolean
    Dim AsByte As Byte
    Dim AsInteger As Integer
    Dim AsLong As Long
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Value)
    If WidthOf(Kind) = NotANumber Then Err.Raise TypeMismatch
    If Kind = KindBoolean Then
        AsBoolean = Value
        AsBoolean = Not AsBoolean
        Inverted = AsBoolean
    ElseIf Kind = KindByte Then
        Whole = Value
        AsByte = 255 - Whole
        Inverted = AsByte
    ElseIf Kind = KindInteger Or Kind = KindEmpty Then
        AsInteger = Value
        AsInteger = Not AsInteger
        Inverted = AsInteger
    ElseIf Kind = KindLongLong Then
        Whole = Value
        Whole = Not Whole
        Inverted = Whole
    Else
        AsLong = Value
        AsLong = Not AsLong
        Inverted = AsLong
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' What an operator before one value gives: the minus sign or Not. Null stays Null.
Public Function Unary(ByVal Operator As Long, ByVal Value As Variant) As Variant
    On Error GoTo Failed
    If VariantPrimitives.GetTag(Value) = KindNull Then
        Unary = Value
    ElseIf Operator = OperatorMinus Then
        Unary = Opposite(Value)
    Else
        Unary = Inverted(Value)
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function
