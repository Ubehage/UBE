Attribute VB_Name = "Program"
' A program with errors: every line marked "error" must be reported with the
' message in expected.txt, and nothing else.
Option Explicit

Private Value As Long
Private Value As Integer                ' error: duplicate

Sub Main()
    Dim A As Long
    Dim B As Integer
    Dim A As Long                       ' error: duplicate
    C = 1                               ' error: not defined
    Change B                            ' error: ByRef type mismatch
    Change (B)
    Change B + 1
    Missing 1                           ' error: not defined
    Change                              ' error: argument missing
    Change A, A                         ' error: too many arguments
    Select Case A                       ' error: not supported yet
    Case 1
        A = 2
    End Select
    A = "text"                          ' error: not supported yet
    Dim S As String                     ' error: not supported yet
    A = Twice                           ' error: a Sub has no value
    Exit Function                       ' error: Exit Function in a Sub
    Exit For                            ' error: not in a For
    A = 1.5                             ' error: not supported yet
    A = 99999999999999999999            ' error: overflow
    A = &H10000%                        ' error: overflow
    Dim D                               ' error: Variant
    A% = 1                              ' error: type character
End Sub

Sub Change(Number As Long)
    Number = Number + 1
End Sub

Sub Twice()
End Sub
