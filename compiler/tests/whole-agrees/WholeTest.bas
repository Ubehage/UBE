Attribute VB_Name = "WholeTest"
' The test program of the gate whole-agrees. It reads cases.txt from the folder named on
' its command line, works each case out with bootstrap\host\Whole.bas and writes one line
' per case to results.txt. The gate compares the lines with values PowerShell works out
' with exact arithmetic. A VB6 error in a case is written as "error <number>", so that a
' failing case never stops the program.
'
' A case is an operation and its operands, separated by single spaces. Operands are
' decimal text read with WholeFromText; "<empty>" stands for empty text.
Option Explicit

' The value a result holds before an operation that may fail; a failing operation must
' leave it there.
Private Const Sentinel As Long = 4242
Private Const SentinelText As String = "4242"

' Reads the cases and writes the results.
Public Sub Main()
    Dim Folder As String
    Dim InFile As Integer
    Dim OutFile As Integer
    Dim Line As String
    Folder = Replace(Command$, """", "")
    If Right$(Folder, 1) <> "\" Then Folder = Folder & "\"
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

' Works out one case and returns its result line.
Private Function RunCase(Line As String) As String
    Dim Parts() As String
    Dim A As Whole
    Dim B As Whole
    Dim R As Whole
    Dim Value As Long
    On Error GoTo Failed
    Parts = Split(Line, " ")
    Select Case Parts(0)
    Case "text"
        If Parts(1) = "<empty>" Then Parts(1) = ""
        Parts(1) = Replace(Parts(1), "<space>", " ")
        R = WholeFromLong(Sentinel)
        RunCase = Checked(WholeFromText(Parts(1), R), R, SentinelText)
        Exit Function
    Case "long"
        R = WholeFromLong(CLng(Parts(1)))
        RunCase = "ok " & WholeToText(R)
        Exit Function
    End Select
    If Not WholeFromText(Parts(1), A) Then
        RunCase = "bad operand " & Parts(1)
        Exit Function
    End If
    If UBound(Parts) >= 2 Then
        If Parts(0) <> "shl" And Parts(0) <> "shr" Then
            If Not WholeFromText(Parts(2), B) Then
                RunCase = "bad operand " & Parts(2)
                Exit Function
            End If
        End If
    End If
    ' A failing operation must leave its result as it was: R holds a sentinel.
    R = WholeFromLong(Sentinel)
    Select Case Parts(0)
    Case "add"
        RunCase = Checked(WholeAdd(A, B, R), R, SentinelText)
    Case "sub"
        RunCase = Checked(WholeSubtract(A, B, R), R, SentinelText)
    Case "mul"
        RunCase = Checked(WholeMultiply(A, B, R), R, SentinelText)
    Case "div"
        RunCase = Checked(WholeDivide(A, B, R), R, SentinelText)
    Case "mod"
        RunCase = Checked(WholeModulo(A, B, R), R, SentinelText)
    Case "neg"
        RunCase = Checked(WholeNegate(A, R), R, SentinelText)
    Case "and"
        RunCase = WholeToText(WholeAnd(A, B))
    Case "or"
        RunCase = WholeToText(WholeOr(A, B))
    Case "xor"
        RunCase = WholeToText(WholeXor(A, B))
    Case "not"
        RunCase = WholeToText(WholeNot(A))
    Case "shl"
        RunCase = WholeToText(WholeShiftLeft(A, CLng(Parts(2))))
    Case "shr"
        RunCase = WholeToText(WholeShiftRight(A, CLng(Parts(2))))
    Case "cmp"
        RunCase = CStr(WholeCompare(A, B))
    Case "hex"
        RunCase = WholeToHex(A)
    Case "dec"
        RunCase = WholeToText(A)
    Case "tolong"
        Value = Sentinel
        If WholeToLong(A, Value) Then
            RunCase = "ok " & CStr(Value)
        ElseIf Value = Sentinel Then
            RunCase = "false"
        Else
            RunCase = "false, but the result was changed to " & CStr(Value)
        End If
    Case "self"
        ' The result written into an operand: R = A + A with A passed as all three.
        R = A
        RunCase = Checked(WholeAdd(R, R, R), R, WholeToText(A))
    Case Else
        RunCase = "unknown operation " & Parts(0)
    End Select
    Exit Function
Failed:
    RunCase = "error " & Err.Number
End Function

' The result line of an operation that can fail: "ok <value>", or "false" when it
' failed and left its result as Unchanged.
Private Function Checked(ByVal Fits As Boolean, R As Whole, Unchanged As String) As String
    If Fits Then
        Checked = "ok " & WholeToText(R)
    ElseIf WholeToText(R) = Unchanged Then
        Checked = "false"
    Else
        Checked = "false, but the result was changed to " & WholeToText(R)
    End If
End Function
