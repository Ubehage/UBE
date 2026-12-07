Attribute VB_Name = "SoftFloatTest"
' The test program of the gate soft-float. It reads cases.txt from the folder named on its
' command line, works each case out with std-lib\src\portable\SoftFloat.bas and writes one
' line per case to results.txt, and the time each run of cases of one operation took (in
' microseconds) to timing.txt. The gate
' compares the lines with what SSE2 and exact arithmetic give. A VB6 error in a case is
' written as "error <number>", so that a failing case never stops the program.
'
' A case is an operation and its operands, separated by single spaces. Double operands
' are 16 hex digits, Single operands 8, whole numbers 16 (the 64 bits). Text operands
' write "<empty>" for empty text and "<space>" for a space.
Option Explicit

Private Declare Function GetTickCount Lib "kernel32" () As Long
Private Declare Function QueryPerformanceCounter Lib "kernel32" (Counter As Currency) As Long
Private Declare Function QueryPerformanceFrequency Lib "kernel32" (Frequency As Currency) As Long

' 2^31, added to a Whole for the top bit of its low 32 bits.
Private TwoPower31 As Whole

' Reads the cases and writes the results and the time per operation.
Public Sub Main()
    Dim Folder As String
    Dim InFile As Integer
    Dim OutFile As Integer
    Dim TimeFile As Integer
    Dim Line As String
    Dim Operation As String
    Dim Current As String
    Dim Count As Long
    Dim Started As Currency
    Dim Finished As Currency
    Dim Frequency As Currency
    Folder = Replace(Command$, """", "")
    If Right$(Folder, 1) <> "\" Then Folder = Folder & "\"
    TwoPower31 = WholeShiftLeft(WholeFromLong(1), 31)
    InFile = FreeFile
    Open Folder & "cases.txt" For Input As #InFile
    OutFile = FreeFile
    Open Folder & "results.txt" For Output As #OutFile
    TimeFile = FreeFile
    Open Folder & "timing.txt" For Output As #TimeFile
    Call QueryPerformanceFrequency(Frequency)
    Call QueryPerformanceCounter(Started)
    Do While Not EOF(InFile)
        Line Input #InFile, Line
        Operation = Left$(Line, InStr(Line & " ", " ") - 1)
        If Operation <> Current Then
            Call QueryPerformanceCounter(Finished)
            If Count > 0 Then Print #TimeFile, Current & " " & Count & " " & Format$(CDbl(Finished - Started) * 1000000# / CDbl(Frequency), "0")
            Current = Operation
            Count = 0
            Started = Finished
        End If
        Print #OutFile, RunCase(Line)
        Count = Count + 1
    Loop
    Call QueryPerformanceCounter(Finished)
    If Count > 0 Then Print #TimeFile, Current & " " & Count & " " & Format$(CDbl(Finished - Started) * 1000000# / CDbl(Frequency), "0")
    Close #InFile
    Close #OutFile
    Close #TimeFile
End Sub

' A Whole from up to 16 hex digits (the 64 bits).
Private Function HexWhole(Text As String) As Whole
    Dim Padded As String
    Dim High As Long
    Dim Low As Long
    Dim Result As Whole
    Dim Piece As Whole
    Padded = Right$("0000000000000000" & Text, 16)
    High = CLng("&H" & Left$(Padded, 8))
    Low = CLng("&H" & Right$(Padded, 8))
    Result = WholeShiftLeft(WholeFromLong(High), 32)
    Piece = WholeFromLong(Low And &H7FFFFFFF)
    Call WholeAdd(Result, Piece, Result)
    If Low < 0 Then Call WholeAdd(Result, TwoPower31, Result)
    HexWhole = Result
End Function

' The 64 bits of a Whole as 16 hex digits.
Private Function Hex16(Value As Whole) As String
    Hex16 = Right$("0000000000000000" & WholeToHex(Value), 16)
End Function

' The low 32 bits of a Whole (a Single) as 8 hex digits.
Private Function Hex8(Value As Whole) As String
    Hex8 = Right$("00000000" & WholeToHex(Value), 8)
End Function

' Text operand: "<empty>" is empty text, "<space>" a space.
Private Function TextOperand(Text As String) As String
    If Text = "<empty>" Then
        TextOperand = ""
    Else
        TextOperand = Replace(Text, "<space>", " ")
    End If
End Function

' Works out one case and returns its result line.
Private Function RunCase(Line As String) As String
    Dim Parts() As String
    Dim A As Whole
    Dim B As Whole
    Dim R As Whole
    Dim High As Whole
    Dim Low As Whole
    Dim Value As DecimalValue
    Dim Status As Long
    On Error GoTo Failed
    Parts = Split(Line, " ")
    Select Case Parts(0)
    Case "dadd", "dsub", "dmul", "ddiv", "dpow", "dwdiv", "dwmod"
        A = HexWhole(Parts(1))
        B = HexWhole(Parts(2))
        Select Case Parts(0)
        Case "dadd": Status = DoubleAdd(A, B, R)
        Case "dsub": Status = DoubleSubtract(A, B, R)
        Case "dmul": Status = DoubleMultiply(A, B, R)
        Case "ddiv": Status = DoubleDivide(A, B, R)
        Case "dpow": Status = DoublePower(A, B, R)
        Case "dwdiv": Status = DoubleWholeDivide(A, B, R)
        Case "dwmod": Status = DoubleWholeModulo(A, B, R)
        End Select
        RunCase = Status & " " & Hex16(R)
    Case "sadd", "ssub", "smul", "sdiv"
        A = HexWhole(Parts(1))
        B = HexWhole(Parts(2))
        Select Case Parts(0)
        Case "sadd": Status = SingleAdd(A, B, R)
        Case "ssub": Status = SingleSubtract(A, B, R)
        Case "smul": Status = SingleMultiply(A, B, R)
        Case "sdiv": Status = SingleDivide(A, B, R)
        End Select
        ' A widened result is a Double.
        If Status = FloatWidened Then RunCase = Status & " " & Hex16(R) Else RunCase = Status & " " & Hex8(R)
    Case "dcmp"
        A = HexWhole(Parts(1))
        B = HexWhole(Parts(2))
        RunCase = CStr(DoubleCompare(A, B))
    Case "scmp"
        A = HexWhole(Parts(1))
        B = HexWhole(Parts(2))
        RunCase = CStr(SingleCompare(A, B))
    Case "dneg"
        A = HexWhole(Parts(1))
        RunCase = Hex16(DoubleNegate(A))
    Case "sneg"
        A = HexWhole(Parts(1))
        RunCase = Hex8(SingleNegate(A))
    Case "s2d"
        A = HexWhole(Parts(1))
        RunCase = Hex16(SingleToDouble(A))
    Case "d2s"
        A = HexWhole(Parts(1))
        Status = DoubleToSingle(A, R)
        RunCase = Status & " " & Hex8(R)
    Case "w2d"
        A = HexWhole(Parts(1))
        RunCase = Hex16(WholeToDouble(A))
    Case "w2s"
        A = HexWhole(Parts(1))
        RunCase = Hex8(WholeToSingle(A))
    Case "p2d"
        A = HexWhole(Parts(1))
        B = HexWhole(Parts(2))
        RunCase = Hex16(WholePairToDouble(A, B))
    Case "p2s"
        A = HexWhole(Parts(1))
        B = HexWhole(Parts(2))
        RunCase = Hex8(WholePairToSingle(A, B))
    Case "d2w", "s2w"
        A = HexWhole(Parts(1))
        R = WholeFromLong(0)
        If Parts(0) = "d2w" Then Status = DoubleToWhole(A, R) Else Status = SingleToWhole(A, R)
        If Status = 0 Then RunCase = "0 " & Hex16(R) Else RunCase = CStr(Status)
    Case "d2p", "s2p"
        A = HexWhole(Parts(1))
        If Parts(0) = "d2p" Then Status = DoubleToWholePair(A, High, Low) Else Status = SingleToWholePair(A, High, Low)
        If Status = 0 Then RunCase = "0 " & Hex16(High) & " " & Hex16(Low) Else RunCase = CStr(Status)
    Case "d2c"
        A = HexWhole(Parts(1))
        Status = DoubleToCurrency(A, R)
        If Status = 0 Then RunCase = "0 " & Hex16(R) Else RunCase = CStr(Status)
    Case "c2d"
        A = HexWhole(Parts(1))
        RunCase = Hex16(CurrencyToDouble(A))
    Case "d2date"
        A = HexWhole(Parts(1))
        Status = DoubleToDate(A, R)
        If Status = 0 Then RunCase = "0 " & Hex16(R) Else RunCase = CStr(Status)
    Case "dec2d", "dec2s"
        Value.High = HexWhole(Parts(1))
        Value.Low = HexWhole(Parts(2))
        Value.Places = CLng(Parts(3))
        Value.Negative = (Parts(4) = "1")
        If Parts(0) = "dec2d" Then
            Status = DecimalToDouble(Value, R)
            If Status = 0 Then RunCase = "0 " & Hex16(R) Else RunCase = CStr(Status)
        Else
            Status = DecimalToSingle(Value, R)
            If Status = 0 Then RunCase = "0 " & Hex8(R) Else RunCase = CStr(Status)
        End If
    Case "d2dec", "s2dec"
        A = HexWhole(Parts(1))
        If Parts(0) = "d2dec" Then Status = DoubleToDecimal(A, Value) Else Status = SingleToDecimal(A, Value)
        If Status = 0 Then
            RunCase = "0 " & Hex16(Value.High) & " " & Hex16(Value.Low) & " " & Value.Places & " " & IIf(Value.Negative, "1", "0")
        Else
            RunCase = CStr(Status)
        End If
    Case "t2d"
        Status = TextToDouble(TextOperand(Parts(1)), R)
        RunCase = Status & " " & Hex16(R)
    Case "t2s"
        Status = TextToSingle(TextOperand(Parts(1)), R)
        RunCase = Status & " " & Hex8(R)
    Case "d2t"
        A = HexWhole(Parts(1))
        RunCase = DoubleToText(A, CLng(Parts(2)), Parts(3))
    Case "s2t"
        A = HexWhole(Parts(1))
        RunCase = SingleToText(A, CLng(Parts(2)), Parts(3))
    Case "measure"
        RunCase = MeasureWhole(CLng(Parts(1)))
    Case Else
        RunCase = "unknown operation " & Parts(0)
    End Select
    Exit Function
Failed:
    RunCase = "error " & Err.Number & " " & Err.Description
End Function

' The time one Whole operation takes, as the operations SoftFloat calls are used: each run
' Count times; returns "name=nanoseconds" pairs.
Private Function MeasureWhole(ByVal Count As Long) As String
    Dim A As Whole
    Dim B As Whole
    Dim R As Whole
    Dim Index As Long
    Dim Started As Long
    Dim Text As String
    Dim Digits As String
    A = HexWhole("3FF123456789ABCD")
    B = HexWhole("0012345678ABCDEF")
    Started = GetTickCount
    For Index = 1 To Count
        Digits = WholeToHex(A)
    Next
    Text = Text & "WholeToHex=" & Nanoseconds(GetTickCount - Started, Count)
    Started = GetTickCount
    For Index = 1 To Count
        R = WholeFromLong(Index)
    Next
    Text = Text & " WholeFromLong=" & Nanoseconds(GetTickCount - Started, Count)
    Started = GetTickCount
    For Index = 1 To Count
        R = WholeShiftLeft(B, 32)
    Next
    Text = Text & " WholeShiftLeft=" & Nanoseconds(GetTickCount - Started, Count)
    Started = GetTickCount
    For Index = 1 To Count
        Call WholeAdd(A, B, R)
    Next
    Text = Text & " WholeAdd=" & Nanoseconds(GetTickCount - Started, Count)
    Started = GetTickCount
    For Index = 1 To Count
        R = WholeAnd(A, B)
    Next
    Text = Text & " WholeAnd=" & Nanoseconds(GetTickCount - Started, Count)
    Started = GetTickCount
    For Index = 1 To Count
        Call WholeMultiply(B, B, R)
    Next
    Text = Text & " WholeMultiply=" & Nanoseconds(GetTickCount - Started, Count)
    Started = GetTickCount
    For Index = 1 To Count
        Call WholeDivide(A, B, R)
    Next
    Text = Text & " WholeDivide=" & Nanoseconds(GetTickCount - Started, Count)
    MeasureWhole = Text
End Function

' Milliseconds for Count runs as nanoseconds per run.
Private Function Nanoseconds(ByVal Milliseconds As Long, ByVal Count As Long) As String
    Nanoseconds = CStr(CLng(CDbl(Milliseconds) * 1000000# / CDbl(Count)))
End Function
