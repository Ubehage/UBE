Attribute VB_Name = "FoldTest"
' The test program of the gate constant-folding. check.ps1 builds it with the seed's
' modules (bootstrap\UBE-Bootstrap.vbp without HostEntry). It reads cases.txt from the
' folder named on its command line, works each case out with ConstantFold and
' ConstantText, and writes one line per case to results.txt.
'
' A case is words separated by single spaces:
'   set danish | set plain            the regional settings of the cases that follow
'   <style> op <Operator> <Form> <Mode> <Left> <Right>
'   <style> conv <Kind> <Value>
'   <style> lit <Flags> <Text>        a number literal with its scanner flags
'   <style> date <Text>               a date literal
'   <style> str <Text>                a string literal
' Style P writes a result as the probe operators\kinds does ("TypeName/VarType/value",
' numbers as Str$ writes them); style X writes it exactly (kind, then the whole number,
' the IEEE bits in hex, Currency's ten-thousandths or the text). A value is
' "<Kind>:<payload>": a whole number in decimal, "Wide:<high>:<low>" for a 128-bit value,
' IEEE bits in hex for Single, Double and Date, ten-thousandths for Currency, text with
' %xx escapes for String, True or False, and nothing for Empty, Null and None (the left
' operand of Not and the minus sign). A failure is written "E<number>"; NB is "not built
' yet" and NC "not a constant".
Option Explicit

Private Settings As RegionalText

' Reads the cases and writes the results.
Public Sub Main()
    Dim Folder As String
    Dim InFile As Integer
    Dim OutFile As Integer
    Dim Line As String
    Folder = Replace(Command$, """", "")
    If Right$(Folder, 1) <> "\" Then Folder = Folder & "\"
    UseSettings "danish"
    InFile = FreeFile
    Open Folder & "cases.txt" For Input As #InFile
    OutFile = FreeFile
    Open Folder & "results.txt" For Output As #OutFile
    Do While Not EOF(InFile)
        Line Input #InFile, Line
        Print #OutFile, RunCase(Line)
    Loop
    Close #InFile
    Close #OutFile
End Sub

' Sets the regional settings: those of the machine the probe was recorded on (Danish), or
' plain ones with a point.
Private Sub UseSettings(Name As String)
    If Name = "danish" Then
        Settings.DecimalSeparator = ","
        Settings.GroupSeparator = "."
        Settings.ShortDateFormat = "dd-MM-yyyy"
        Settings.TimeFormat = "HH:mm:ss"
    Else
        Settings.DecimalSeparator = "."
        Settings.GroupSeparator = ","
        Settings.ShortDateFormat = "M/d/yyyy"
        Settings.TimeFormat = "h:mm:ss tt"
    End If
End Sub

' Works out one case and returns its result line.
Private Function RunCase(Line As String) As String
    Dim Parts() As String
    Dim A As ConstantValue, B As ConstantValue, R As ConstantValue
    Dim Status As Long
    On Error GoTo Failed
    Parts = Split(Line, " ")
    If Parts(0) = "set" Then
        UseSettings Parts(1)
        RunCase = "ok"
        Exit Function
    End If
    Select Case Parts(1)
    Case "op"
        If Not ReadValue(Parts(5), A) Or Not ReadValue(Parts(6), B) Then
            RunCase = "bad operand"
            Exit Function
        End If
        Status = FoldOperator(OperatorNumber(Parts(2)), A, B, CLng(Parts(3)), CLng(Parts(4)), Settings, R)
    Case "conv"
        If Not ReadValue(Parts(3), A) Then
            RunCase = "bad operand"
            Exit Function
        End If
        Status = FoldConversion(A, KindNumber(Parts(2)), Settings, R)
    Case "lit"
        Status = FoldNumberLiteral(Unescaped(Parts(3)), CLng(Parts(2)), R)
    Case "date"
        Status = FoldDateLiteral(Unescaped(Parts(2)), R)
    Case "str"
        R = StringLiteralValue(Unescaped(Parts(2)))
    Case Else
        RunCase = "unknown case " & Parts(1)
        Exit Function
    End Select
    If Status = FoldNotBuilt Then
        RunCase = "NB"
    ElseIf Status = FoldNotConstant Then
        RunCase = "NC"
    ElseIf Status <> 0 Then
        RunCase = "E" & Status
    ElseIf Parts(0) = "P" Then
        RunCase = ProbeText(R)
    Else
        RunCase = ExactText(R)
    End If
    Exit Function
Failed:
    RunCase = "error " & Err.Number
End Function

' Reads "<Kind>:<payload>".
Private Function ReadValue(Text As String, Value As ConstantValue) As Boolean
    Dim Colon As Long
    Dim Kind As String, Payload As String
    Dim Halves() As String
    Dim Number As Whole
    Colon = InStr(Text, ":")
    If Colon = 0 Then Exit Function
    Kind = Left$(Text, Colon - 1)
    Payload = Mid$(Text, Colon + 1)
    Select Case Kind
    Case "None"
        Value.Kind = KindNone
    Case "Empty"
        Value = KindOnlyConstant(KindEmpty)
    Case "Null"
        Value = KindOnlyConstant(KindNull)
    Case "Boolean"
        Value = BooleanConstant(Payload = "True")
    Case "String"
        Value = TextConstant(Unescaped(Payload))
    Case "Single", "Double", "Date"
        If Not WholeFromText("&H" & Payload, Number) Then Exit Function
        Value = FloatConstant(KindNumber(Kind), Number)
    Case "Wide"
        Halves = Split(Payload, ":")
        Value.Kind = KindLongLong
        Value.Beyond64 = True
        If Not WholeFromText(Halves(0), Value.WideNumber.High) Then Exit Function
        If Not WholeFromText(Halves(1), Value.WideNumber.Low) Then Exit Function
    Case Else
        If Not WholeFromText(Payload, Number) Then Exit Function
        Value = WholeConstant(KindNumber(Kind), Number)
    End Select
    ReadValue = True
End Function

' Text with %xx escapes replaced by their characters.
Private Function Unescaped(Text As String) As String
    Dim Position As Long
    Dim Out As String
    Position = 1
    Do While Position <= Len(Text)
        If Mid$(Text, Position, 1) = "%" And Position + 2 <= Len(Text) Then
            Out = Out & ChrW$(CLng("&H" & Mid$(Text, Position + 1, 2)))
            Position = Position + 3
        Else
            Out = Out & Mid$(Text, Position, 1)
            Position = Position + 1
        End If
    Loop
    Unescaped = Out
End Function

' The OperatorId of an operator's name in the probe.
Private Function OperatorNumber(Name As String) As OperatorId
    Dim Names() As String
    Dim Index As Long
    Names = Split("Add Subtract Multiply Divide IntegerDivide Modulo Power Join Equal NotEqual Less Greater " _
        & "LessEqual GreaterEqual Like Is And Or Xor Eqv Imp Not Negate", " ")
    For Index = 0 To UBound(Names)
        If Names(Index) = Name Then OperatorNumber = Index + 1
    Next
End Function

' The ValueKind of a kind's name.
Private Function KindNumber(Name As String) As ValueKind
    Dim Names() As String
    Dim Index As Long
    Names = Split("Boolean Byte Integer Long LongLong LongPtr Single Double Currency Decimal Date String " _
        & "Variant Empty Null Object ErrorValue Error", " ")
    For Index = 0 To UBound(Names)
        If Names(Index) = Name Then KindNumber = Index + 1
    Next
End Function

' A kind's TypeName and VarType, as the probe writes them.
Private Function KindProbeName(ByVal Kind As ValueKind) As String
    Select Case Kind
    Case KindBoolean: KindProbeName = "Boolean/11"
    Case KindByte: KindProbeName = "Byte/17"
    Case KindInteger: KindProbeName = "Integer/2"
    Case KindLong: KindProbeName = "Long/3"
    Case KindLongLong: KindProbeName = "LongLong/20"
    Case KindSingle: KindProbeName = "Single/4"
    Case KindDouble: KindProbeName = "Double/5"
    Case KindCurrency: KindProbeName = "Currency/6"
    Case KindDecimal: KindProbeName = "Decimal/14"
    Case KindDate: KindProbeName = "Date/7"
    Case KindString: KindProbeName = "String/8"
    Case KindEmpty: KindProbeName = "Empty/0"
    Case KindNull: KindProbeName = "Null/1"
    Case Else: KindProbeName = "Kind" & Kind & "/?"
    End Select
End Function

' A result as the probe writes it: numbers as Str$ writes them, without regional
' settings, a date as "date" and its number.
Private Function ProbeText(Value As ConstantValue) As String
    Dim Plain As RegionalText
    Dim Text As String
    Dim AsDouble As ConstantValue
    Plain.DecimalSeparator = "."
    Select Case Value.Kind
    Case KindEmpty
        Text = "Empty"
    Case KindNull
        Text = "Null"
    Case KindString
        Text = """" & Value.Text & """"
    Case KindDate
        AsDouble = FloatConstant(KindDouble, Value.Number)
        If ValueToText(AsDouble, Plain, Text) <> 0 Then Text = "?"
        Text = "date" & StrForm(Text, True)
    Case Else
        If ValueToText(Value, Plain, Text) <> 0 Then Text = "?"
        Text = StrForm(Text, False)
    End Select
    ProbeText = KindProbeName(Value.Kind) & "/" & Text
End Function

' CStr's text of a number as Str$ writes it: no 0 before the point; with Signed a space
' before a number that is not negative.
Private Function StrForm(Text As String, ByVal Signed As Boolean) As String
    Dim Out As String
    Out = Text
    If Left$(Out, 2) = "0." Then Out = Mid$(Out, 2)
    If Left$(Out, 3) = "-0." Then Out = "-" & Mid$(Out, 3)
    If Signed And Left$(Out, 1) <> "-" Then Out = " " & Out
    StrForm = Out
End Function

' A result written exactly: the kind's name, then the value.
Private Function ExactText(Value As ConstantValue) As String
    Dim Text As String
    Select Case Value.Kind
    Case KindSingle
        Text = Right$("00000000" & WholeToHex(Value.Number), 8)
    Case KindDouble, KindDate
        Text = Right$("0000000000000000" & WholeToHex(Value.Number), 16)
    Case KindString
        Text = """" & Value.Text & """"
    Case KindBoolean
        If WholeCompare(Value.Number, WholeFromLong(0)) <> 0 Then Text = "True" Else Text = "False"
    Case KindEmpty, KindNull
        Text = ""
    Case KindDecimal
        Text = WholeToText(Value.DecimalNumber.High) & ":" & WholeToText(Value.DecimalNumber.Low) _
            & "/" & Value.DecimalNumber.Places
        If Value.DecimalNumber.Negative Then Text = "-" & Text
    Case Else
        If Value.Beyond64 Then
            Text = "wide " & WholeToText(Value.WideNumber.High) & ":" & WholeToText(Value.WideNumber.Low)
        Else
            Text = WholeToText(Value.Number)
        End If
    End Select
    If Value.FromBeyond128 Then Text = Text & " beyond128"
    ExactText = KindProbeName(Value.Kind) & "/" & Text
End Function
