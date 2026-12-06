Attribute VB_Name = "OperatorRulesTest"
' The test program of the gate operator-rules. It writes the whole table of
' std-lib\src\portable\OperatorRules.bas in a stable text form to the folder named on its
' command line: operators.txt (every operator, pair of kinds, pair of forms and compare
' mode), conversions.txt (every pair of kinds) and edges.txt (one line per line of
' edges-in.txt: the kind a result takes for a given value). The gate compares the files
' with the expected rows it holds. A VB6 error is written as "error <number>", so that a
' failing line never stops the program.
Option Explicit

' Reads the edge cases and writes the three tables.
Public Sub Main()
    Dim Folder As String
    Folder = Replace(Command$, """", "")
    If Right$(Folder, 1) <> "\" Then Folder = Folder & "\"
    WriteOperators Folder & "operators.txt"
    WriteConversions Folder & "conversions.txt"
    WriteEdges Folder & "edges-in.txt", Folder & "edges.txt"
End Sub

' Writes one line per operator, pair of kinds, pair of forms and compare mode. Binary
' operators take every kind but KindNone on both sides and all nine pairs of the forms T
' (typed), C (constant) and V (held in a Variant); Not and the minus sign take KindNone on
' the left and the forms T, V and C.
Private Sub WriteOperators(Path As String)
    Dim OutFile As Integer
    Dim Operation As Long
    Dim LeftKind As Long
    Dim RightKind As Long
    Dim FormPair As Long
    Dim Mode As Long
    Dim Pairs() As String
    Dim Singles() As String
    Pairs = Split("TT TC TV CT CC CV VT VC VV", " ")
    Singles = Split("T V C", " ")
    OutFile = FreeFile
    Open Path For Output As #OutFile
    For Operation = OperatorAdd To LastOperator
        For RightKind = 1 To LastValueKind
            For Mode = CompareBinary To CompareText
                If Operation = OperatorNot Or Operation = OperatorNegate Then
                    For FormPair = 0 To UBound(Singles)
                        Print #OutFile, OperatorLine(Operation, KindNone, "", RightKind, Singles(FormPair), Mode)
                    Next
                Else
                    For LeftKind = 1 To LastValueKind
                        For FormPair = 0 To UBound(Pairs)
                            Print #OutFile, OperatorLine(Operation, LeftKind, Left$(Pairs(FormPair), 1), RightKind, Right$(Pairs(FormPair), 1), Mode)
                        Next
                    Next
                End If
            Next
        Next
    Next
    Close #OutFile
End Sub

' The line of one operator rule: the key (operator, left kind, right kind, forms, mode)
' and every field of the answer.
Private Function OperatorLine(ByVal Operation As Long, ByVal LeftKind As Long, LeftForm As String, ByVal RightKind As Long, _
        RightForm As String, ByVal Mode As Long) As String
    Dim Answer As OperatorAnswer
    Dim ModeName As String
    On Error GoTo Failed
    If Mode = CompareBinary Then ModeName = "B" Else ModeName = "T"
    OperatorLine = OperatorName(Operation) & " " & KindName(LeftKind) & " " & KindName(RightKind) & " " & LeftForm & RightForm & " " & ModeName
    Answer = OperatorRule(Operation, LeftKind, FormOf(LeftForm), RightKind, FormOf(RightForm), Mode)
    OperatorLine = OperatorLine & " allowed=" & BitText(Answer.Allowed) & " build=" & Answer.BuildError & _
        " result=" & KindName(Answer.ResultKind) & " convert=" & KindName(Answer.ConvertTo) & _
        " method=" & MethodName(Answer.Method) & " wide=" & BitText(Answer.Wide64) & _
        " float=" & BitText(Answer.FloatWhenBeyond128) & _
        " overflow=" & OverflowName(Answer.Overflow) & " text=" & ModeText(Answer.TextMode) & _
        " zero=" & Answer.ZeroDivisorError & " fails=" & Answer.AlwaysFails
    Exit Function
Failed:
    OperatorLine = OperatorLine & " error " & Err.Number
End Function

' Writes one line per pair of kinds (KindNone left out).
Private Sub WriteConversions(Path As String)
    Dim OutFile As Integer
    Dim FromKind As Long
    Dim TargetKind As Long
    Dim Answer As ConversionAnswer
    OutFile = FreeFile
    Open Path For Output As #OutFile
    For FromKind = 1 To LastValueKind
        For TargetKind = 1 To LastValueKind
            Answer = ConversionRule(FromKind, TargetKind)
            Print #OutFile, KindName(FromKind) & " " & KindName(TargetKind) & " allowed=" & BitText(Answer.Allowed) & _
                " build=" & Answer.BuildError & " method=" & ConversionName(Answer.Method) & _
                " errors=" & ErrorList(Answer.Errors) & " fails=" & Answer.AlwaysFails
        Next
    Next
    Close #OutFile
End Sub

' Works out each edge case: "<operator> <left> <form> <right> <form> <value>". The value
' is the exact whole-number result, or "overflow" for a result that does not fit its kind.
' The line written is the kind the result takes, or "error6".
Private Sub WriteEdges(InPath As String, OutPath As String)
    Dim InFile As Integer
    Dim OutFile As Integer
    Dim Line As String
    InFile = FreeFile
    Open InPath For Input As #InFile
    OutFile = FreeFile
    Open OutPath For Output As #OutFile
    Do While Not EOF(InFile)
        Line Input #InFile, Line
        Print #OutFile, EdgeKind(Line)
    Loop
    Close #InFile
    Close #OutFile
End Sub

' The kind the result of one edge case takes.
Private Function EdgeKind(Line As String) As String
    Dim Parts() As String
    Dim Answer As OperatorAnswer
    Dim Value As Whole
    On Error GoTo Failed
    Parts = Split(Line, " ")
    Answer = OperatorRule(OperatorFromName(Parts(0)), KindFromName(Parts(1)), FormOf(Parts(2)), _
        KindFromName(Parts(3)), FormOf(Parts(4)), CompareBinary)
    If Parts(5) = "overflow" Then
        EdgeKind = OverflowText(Answer)
    ElseIf Not Answer.Wide64 Then
        EdgeKind = KindName(Answer.ResultKind)
    ElseIf WholeFromText(Parts(5), Value) Then
        EdgeKind = KindName(NarrowestKind(Value, Answer.ResultKind))
    Else
        EdgeKind = OverflowText(Answer)
    End If
    Exit Function
Failed:
    EdgeKind = "error " & Err.Number
End Function

' Where a result that does not fit goes: error6, Double, or Exact128 (on in 128 bits).
Private Function OverflowText(Answer As OperatorAnswer) As String
    If Answer.Overflow = OverflowError Then OverflowText = "error6" Else OverflowText = OverflowName(Answer.Overflow)
End Function

' The name of an overflow rule in the table.
Private Function OverflowName(ByVal Rule As OverflowRule) As String
    Select Case Rule
    Case OverflowError
        OverflowName = "Error"
    Case OverflowToDouble
        OverflowName = "Double"
    Case OverflowExact128
        OverflowName = "Exact128"
    Case OverflowToDecimal
        OverflowName = "Decimal"
    Case Else
        OverflowName = "?" & Rule
    End Select
End Function

' The operand form of a letter: T typed, C constant, V held in a Variant.
Private Function FormOf(Letter As String) As OperandForm
    Select Case Letter
    Case "C"
        FormOf = FormConstant
    Case "V"
        FormOf = FormInVariant
    Case Else
        FormOf = FormTyped
    End Select
End Function

' 1 for True, 0 for False.
Private Function BitText(ByVal Value As Boolean) As String
    If Value Then BitText = "1" Else BitText = "0"
End Function

' The name of a compare mode in an answer.
Private Function ModeText(ByVal Mode As CompareMode) As String
    Select Case Mode
    Case CompareBinary
        ModeText = "Binary"
    Case CompareText
        ModeText = "Text"
    Case CompareNone
        ModeText = "None"
    Case Else
        ModeText = "?" & Mode
    End Select
End Function

' The names of the kinds, in the order of ValueKind.
Private Function KindName(ByVal Kind As Long) As String
    Dim Names() As String
    Names = Split("None Boolean Byte Integer Long LongLong LongPtr Single Double Currency Decimal Date String " & _
        "Variant Empty Null Object ErrorValue Error", " ")
    If Kind < 0 Or Kind > UBound(Names) Then KindName = "?" & Kind Else KindName = Names(Kind)
End Function

' The kind of a name.
Private Function KindFromName(Name As String) As ValueKind
    Dim Kind As Long
    For Kind = 0 To LastValueKind
        If KindName(Kind) = Name Then
            KindFromName = Kind
            Exit Function
        End If
    Next
    Err.Raise 5
End Function

' The names of the operators, in the order of OperatorId.
Private Function OperatorName(ByVal Operation As Long) As String
    Dim Names() As String
    Names = Split("? Add Subtract Multiply Divide IntegerDivide Modulo Power Join Equal NotEqual Less Greater " & _
        "LessEqual GreaterEqual Like Is And Or Xor Eqv Imp Not Negate", " ")
    If Operation < 1 Or Operation > UBound(Names) Then OperatorName = "?" & Operation Else OperatorName = Names(Operation)
End Function

' The operator of a name.
Private Function OperatorFromName(Name As String) As OperatorId
    Dim Operation As Long
    For Operation = OperatorAdd To LastOperator
        If OperatorName(Operation) = Name Then
            OperatorFromName = Operation
            Exit Function
        End If
    Next
    Err.Raise 5
End Function

' The names of the operator methods, in the order of OperatorMethod.
Private Function MethodName(ByVal Method As Long) As String
    Dim Names() As String
    Names = Split("None Refused IntegerChecked64 Bitwise SingleIEEE DoubleIEEE Power CurrencyScaled DecimalExact " & _
        "TextJoin TextCompare TextLike NumericCompare CompareTextAsNumber CompareNumberBeforeText ReferenceCompare " & _
        "NullPropagate NullLogical DefaultMember VariantDynamic AlwaysFails TextCompareLocalBoolean CompareTextAsLocalBoolean", " ")
    If Method < 0 Or Method > UBound(Names) Then MethodName = "?" & Method Else MethodName = Names(Method)
End Function

' The names of the conversion methods, in the order of ConversionMethod.
Private Function ConversionName(ByVal Method As Long) As String
    Dim Names() As String
    Names = Split("Same Exact RangeChecked RoundToEven FloatRound Scaled ToDecimal ToDate ToBoolean FromBoolean " & _
        "ParseText FormatText Empty ToVariant FromVariant DefaultMember ObjectReference AlwaysFails Refused Unknown", " ")
    If Method < 0 Or Method > UBound(Names) Then ConversionName = "?" & Method Else ConversionName = Names(Method)
End Function

' The VB6 error numbers of a set of RunErrorFlags, in increasing order, or "none".
Private Function ErrorList(ByVal Errors As Long) As String
    Dim Text As String
    If Errors And RunErrorOverflow Then Text = Text & ",6"
    If Errors And RunErrorTypeMismatch Then Text = Text & ",13"
    If Errors And RunErrorObjectVariable Then Text = Text & ",91"
    If Errors And RunErrorInvalidNull Then Text = Text & ",94"
    If Errors And RunErrorObjectRequired Then Text = Text & ",424"
    If Errors And RunErrorNoDefaultMember Then Text = Text & ",438"
    If Errors And Not 63 Then Text = Text & ",?"
    If Text = "" Then ErrorList = "none" Else ErrorList = Mid$(Text, 2)
End Function
