Attribute VB_Name = "Values"
' Uses Empty and Null as values: gives them to variables of each kind, hands them to the conversion
' functions, uses them as conditions and writes them as they stand in a statement. Each answer, or
' the number of the error, is one line of results.txt. The same file is built by Visual Basic 6
' (vb6-probe.ps1) and by the compiler (check.ps1).
Option Explicit

' The value with the number K: Null, a Variant that holds nothing, 1 and 0.
Private Function Held(ByVal K As Long) As Variant
    Select Case K
    Case 0: Held = Null
    Case 1: Held = Empty
    Case 2: Held = CInt(1)
    Case 3: Held = CInt(0)
    End Select
End Function

' The kind of a result and its value, as one text.
Private Function Shown(ByVal R As Variant) As String
    Dim Kind As Long
    Kind = VarType(R)
    If Kind = 11 Then
        If R Then
            Shown = "11|-1"
        Else
            Shown = "11|0"
        End If
    ElseIf Kind = 8 Then
        Shown = "8|[" & R & "]"
    ElseIf Kind < 2 Then
        Shown = Kind & "|"
    Else
        Shown = Kind & "|" & Str(R)
    End If
End Function

' Gives the value to a variable of a declared kind.
Private Sub Given(ByVal K As Long, ByVal Kind As Long)
    Dim V As Variant, X As Variant
    Dim F As Boolean, B As Byte, I As Integer, L As Long, S As Single, D As Double, T As String
    V = Held(K)
    On Error GoTo Failed
    Select Case Kind
    Case 1
        F = V
        X = F
    Case 2
        B = V
        X = B
    Case 3
        I = V
        X = I
    Case 4
        L = V
        X = L
    Case 5
        S = V
        X = S
    Case 6
        D = V
        X = D
    Case 7
        T = V
        X = T
    End Select
    Print #1, "given|" & K & "|" & Kind & "|" & Shown(X)
    Exit Sub
Failed:
    Print #1, "given|" & K & "|" & Kind & "|E|" & Err.Number
End Sub

' Hands the value to a function of the language.
Private Sub Converted(ByVal K As Long, ByVal Which As Long)
    Dim V As Variant, X As Variant
    V = Held(K)
    On Error GoTo Failed
    Select Case Which
    Case 1: X = CBool(V)
    Case 2: X = CByte(V)
    Case 3: X = CInt(V)
    Case 4: X = CLng(V)
    Case 5: X = CSng(V)
    Case 6: X = CDbl(V)
    Case 7: X = CStr(V)
    Case 8: X = CVar(V)
    Case 9: X = Int(V)
    Case 10: X = Fix(V)
    Case 11: X = IsNull(V)
    Case 12: X = IsEmpty(V)
    Case 13: X = VarType(V)
    Case 14: X = Hex(V)
    Case 15: X = Oct(V)
    Case 16: X = Str(V)
    End Select
    Print #1, "converted|" & K & "|" & Which & "|" & Shown(X)
    Exit Sub
Failed:
    Print #1, "converted|" & K & "|" & Which & "|E|" & Err.Number
End Sub

' Uses the value where a statement asks whether something is so.
Private Sub Asked(ByVal K As Long, ByVal Which As Long)
    Dim V As Variant
    Dim R As String
    Dim Count As Long
    V = Held(K)
    On Error GoTo Failed
    R = "neither"
    Select Case Which
    Case 1
        If V Then
            R = "then"
        Else
            R = "else"
        End If
    Case 2
        If Not V Then
            R = "then"
        Else
            R = "else"
        End If
    Case 3
        If V = 1 Then
            R = "then"
        Else
            R = "else"
        End If
    Case 4
        If V And False Then
            R = "then"
        Else
            R = "else"
        End If
    Case 5
        If V Or True Then
            R = "then"
        Else
            R = "else"
        End If
    Case 6
        If Count = 1 Then
            R = "then"
        ElseIf V Then
            R = "elseif"
        Else
            R = "else"
        End If
    End Select
    Print #1, "asked|" & K & "|" & Which & "|" & R
    Exit Sub
Failed:
    Print #1, "asked|" & K & "|" & Which & "|E|" & Err.Number
End Sub

' Uses the value where a loop asks whether to go on.
Private Sub Looped(ByVal K As Long, ByVal Which As Long)
    Dim V As Variant
    Dim R As String
    Dim Count As Long
    V = Held(K)
    On Error GoTo Failed
    Select Case Which
    Case 7
        Do While V
            Count = Count + 1
            If Count = 3 Then Exit Do
        Loop
        R = "ran " & Count
    Case 8
        Do Until V
            Count = Count + 1
            If Count = 3 Then Exit Do
        Loop
        R = "ran " & Count
    Case 9
        Do
            Count = Count + 1
            If Count = 3 Then Exit Do
        Loop While V
        R = "ran " & Count
    Case 10
        Do
            Count = Count + 1
            If Count = 3 Then Exit Do
        Loop Until V
        R = "ran " & Count
    Case 11
        While V And Count < 3
            Count = Count + 1
        Wend
        R = "ran " & Count
    End Select
    Print #1, "asked|" & K & "|" & Which & "|" & R
    Exit Sub
Failed:
    Print #1, "asked|" & K & "|" & Which & "|E|" & Err.Number
End Sub

' Uses the value in Select Case and compares it with itself.
Private Sub Chosen(ByVal K As Long, ByVal Which As Long)
    Dim V As Variant
    Dim R As String
    V = Held(K)
    On Error GoTo Failed
    R = "neither"
    Select Case Which
    Case 12
        Select Case V
        Case 0
            R = "zero"
        Case 1
            R = "one"
        Case Else
            R = "else"
        End Select
    Case 13
        If V = V Then
            R = "then"
        Else
            R = "else"
        End If
    Case 14
        If V <> V Then
            R = "then"
        Else
            R = "else"
        End If
    End Select
    Print #1, "asked|" & K & "|" & Which & "|" & R
    Exit Sub
Failed:
    Print #1, "asked|" & K & "|" & Which & "|E|" & Err.Number
End Sub

Private Function TakesLong(ByVal Number As Long) As Long
    TakesLong = Number + 1
End Function

Private Function TakesVariant(ByVal Value As Variant) As Variant
    TakesVariant = Value
End Function

Private Function GivesNull() As Variant
    GivesNull = Null
End Function

' Empty and Null written as they stand in a statement.
Private Sub Written(ByVal Which As Long)
    Dim X As Variant
    On Error GoTo Failed
    X = "untouched"
    Select Case Which
    Case 1: X = Null
    Case 2: X = Empty
    Case 3: X = Null + 1
    Case 4: X = Empty + 1
    Case 5: X = Null & "a"
    Case 6: X = Empty & "a"
    Case 7: X = Null & Null
    Case 8: X = Empty = 0
    Case 9: X = Empty = ""
    Case 10: X = Null = Null
    Case 11: X = IsNull(Null)
    Case 12: X = IsEmpty(Empty)
    Case 13: X = IsEmpty(Null)
    Case 14: X = Not Null
    Case 15: X = -Null
    End Select
    Print #1, "written|" & Which & "|" & Shown(X)
    Exit Sub
Failed:
    Print #1, "written|" & Which & "|E|" & Err.Number
End Sub

' Empty and Null handed to procedures and given to variables of a declared kind.
Private Sub Handed(ByVal Which As Long)
    Dim X As Variant
    Dim L As Long
    Dim T As String
    On Error GoTo Failed
    X = "untouched"
    Select Case Which
    Case 16: X = TakesVariant(Null)
    Case 17: X = GivesNull()
    Case 18: X = TakesLong(Null)
    Case 19: X = TakesLong(Empty)
    Case 20
        L = 7
        L = Null
        X = L
    Case 21
        L = 7
        L = Empty
        X = L
    Case 22
        T = "x"
        T = Empty
        X = T
    End Select
    Print #1, "written|" & Which & "|" & Shown(X)
    Exit Sub
Failed:
    Print #1, "written|" & Which & "|E|" & Err.Number
End Sub

' Empty and Null as a condition and beside And and Or.
Private Sub Weighed(ByVal Which As Long)
    Dim X As Variant
    On Error GoTo Failed
    X = "untouched"
    Select Case Which
    Case 23
        If Null Then
            X = "then"
        Else
            X = "else"
        End If
    Case 24
        If Empty Then
            X = "then"
        Else
            X = "else"
        End If
    Case 25
        X = 5
        X = Empty
    Case 26: X = VarType(Null)
    Case 27: X = VarType(Empty)
    Case 28: X = Null Or True
    Case 29: X = Null And False
    Case 30: X = Null And True
    End Select
    Print #1, "written|" & Which & "|" & Shown(X)
    Exit Sub
Failed:
    Print #1, "written|" & Which & "|E|" & Err.Number
End Sub

' Writes the value to the file with Print and with Write.
Private Sub Filed(ByVal K As Long)
    Dim V As Variant
    V = Held(K)
    On Error GoTo Failed
    Print #1, "printed|" & K & "|"; V
    Write #1, "filed", K, V
    Exit Sub
Failed:
    Print #1, "filed|" & K & "|E|" & Err.Number
End Sub

Sub Main()
    Dim K As Long, Which As Long
    Open "results.txt" For Output As #1
    For K = 0 To 3
        For Which = 1 To 7
            Given K, Which
        Next
        For Which = 1 To 16
            Converted K, Which
        Next
        For Which = 1 To 6
            Asked K, Which
        Next
        For Which = 7 To 11
            Looped K, Which
        Next
        For Which = 12 To 14
            Chosen K, Which
        Next
        Filed K
    Next
    For Which = 1 To 15
        Written Which
    Next
    For Which = 16 To 22
        Handed Which
    Next
    For Which = 23 To 30
        Weighed Which
    Next
    Close #1
End Sub
