Attribute VB_Name = "Untyped"
' Declares variables, arrays, parameters, functions and members of a class without a type and
' writes the kind and the value each holds, or the number of the error, as one line of results.txt.
' The same file is built by Visual Basic 6 (vb6-probe.ps1) and by the compiler (check.ps1).
Option Explicit

Private Kept
Public Seen
Dim Plain
Private Many(2)
Private Loose()

' The kind of a value and the value, as one text.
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

Private Sub Report(ByVal Group As String, ByVal Number As Long, ByVal R As Variant)
    Print #1, Group & "|" & Number & "|" & Shown(R)
End Sub

Private Sub Failed(ByVal Group As String, ByVal Number As Long)
    Print #1, Group & "|" & Number & "|E|" & Err.Number
End Sub

' A Function without a type gives whatever it is given.
Private Function Answer(ByVal Which As Long)
    Select Case Which
    Case 1: Answer = CLng(7)
    Case 2: Answer = "seven"
    Case 3: Answer = 2.5
    Case 4: Answer = True
    Case 5: Answer = Null
    End Select
End Function

' A parameter without a type or a way of passing refers to what the caller hands over.
Private Function Doubled(X)
    Doubled = X + X
    X = "changed"
End Function

Private Function Halved(ByVal X)
    Halved = X / 2
    X = 0
End Function

Private Sub Bumped(X, ByVal Amount)
    X = X + Amount
End Sub

Private Function Joined(First, Second) As String
    Joined = First & "-" & Second
End Function

Private Sub Locals()
    Dim A, B As Long, C
    Dim D$, E
    Report "local", 1, A
    Report "local", 2, B
    Report "local", 3, C
    Report "local", 4, D
    Report "local", 5, E
    A = "text"
    C = 1.5
    E = True
    Report "local", 6, A
    Report "local", 7, C
    Report "local", 8, E
    A = CLng(3)
    Report "local", 9, A
    A = A & B
    Report "local", 10, A
    E = Null
    Report "local", 11, E
    E = Empty
    Report "local", 12, E
    C = C + C
    Report "local", 13, C
End Sub

Private Sub Modules()
    Report "module", 1, Kept
    Report "module", 2, Seen
    Report "module", 3, Plain
    Kept = CLng(5)
    Seen = "s"
    Plain = False
    Report "module", 4, Kept
    Report "module", 5, Seen
    Report "module", 6, Plain
    Kept = Seen & Seen
    Report "module", 7, Kept
End Sub

Private Sub Arrays()
    Dim Row(3), Grown()
    Report "array", 1, Row(0)
    Row(0) = CLng(1)
    Row(1) = "two"
    Row(2) = 3.5
    Report "array", 2, Row(0)
    Report "array", 3, Row(1)
    Report "array", 4, Row(2)
    Report "array", 5, Row(3)
    Report "array", 6, CLng(UBound(Row))
    ReDim Grown(2)
    Grown(2) = "last"
    Report "array", 7, Grown(0)
    Report "array", 8, Grown(2)
    Report "array", 9, CLng(UBound(Grown))
    Many(1) = True
    Report "array", 10, Many(1)
    Report "array", 11, Many(2)
    ReDim Loose(1)
    Loose(1) = CLng(9)
    Report "array", 12, Loose(1)
    Report "array", 13, Loose(0)
End Sub

Private Sub Parameters()
    Dim V, W
    V = CLng(21)
    Report "parameter", 1, Doubled(V)
    Report "parameter", 2, V
    V = CLng(10)
    Report "parameter", 3, Halved(V)
    Report "parameter", 4, V
    Bumped V, CLng(5)
    Report "parameter", 5, V
    Bumped V, "5"
    Report "parameter", 6, V
    Report "parameter", 7, Halved("9")
    V = "ab"
    Report "parameter", 8, Doubled(V)
    W = CLng(2)
    Report "parameter", 9, Joined(V, W)
    Report "parameter", 10, Halved(Null)
    Report "parameter", 11, Halved(Empty)
End Sub

' A variable of a declared type handed to a parameter without a type.
Private Sub Typed()
    Dim L As Long, S As String, D As Double
    L = 4
    Bumped L, CLng(1)
    Report "typed", 1, L
    S = "ab"
    Report "typed", 2, Doubled(S)
    Report "typed", 3, S
    D = 1.5
    Report "typed", 4, Halved(D)
    Report "typed", 5, Joined(L, S)
    L = 6
    On Error GoTo Wrong
    Report "typed", 6, Doubled(L)
    Exit Sub
Wrong:
    Failed "typed", 6
End Sub

Private Function Stepped(Count As Long) As Long
    Count = Count + 1
    Stepped = Count
End Function

' A value that is not a variable handed to a parameter that refers to what it is given.
Private Sub Values()
    Const Seven As Long = 7
    Dim L As Long
    Report "value", 1, Doubled(CLng(4))
    Report "value", 2, Doubled("a" & "b")
    Report "value", 3, Joined(CLng(2) * 3, True)
    Report "value", 4, Stepped(CLng(4) + 1)
    Report "value", 5, Stepped(2.6)
    Report "value", 6, Stepped(Seven)
    Report "value", 7, Seven
    Report "value", 8, Stepped("41")
    L = 9
    Report "value", 9, Stepped((L))
    Report "value", 10, L
    Report "value", 11, Stepped(L)
    Report "value", 12, L
    Bumped 5, 1
    Report "value", 13, Doubled(Answer(2))
End Sub

Private Sub Results()
    Dim K As Long, L As Long, T As String
    For K = 1 To 6
        Report "result", K, Answer(K)
    Next
    L = Answer(1)
    Report "result", 7, L
    T = "no"
    If Answer(4) Then T = "yes"
    Report "result", 8, T
    Report "result", 9, Answer(1) + Answer(3)
    T = Answer(2)
    Report "result", 10, T
    On Error GoTo Wrong
    L = Answer(2)
    Report "result", 11, L
    Exit Sub
Wrong:
    Failed "result", 11
End Sub

Private Sub Members()
    Dim H As Holder, V
    Set H = New Holder
    Report "member", 1, H.Label
    H.Label = "name"
    Report "member", 2, H.Label
    H.Label = CLng(8)
    Report "member", 3, H.Label
    Report "member", 4, H.Content
    H.Content = 2.5
    Report "member", 5, H.Content
    H.Content = "kept"
    V = H.Content
    Report "member", 6, V
    Report "member", 7, H.Twice(V)
    Report "member", 8, H.Twice(CLng(4))
End Sub

Private Sub Loops()
    Dim Item, Row(2), Total, Count As Long
    Row(0) = CLng(1)
    Row(1) = "b"
    Row(2) = True
    Total = ""
    For Each Item In Row
        Total = Total & Item & ";"
        Count = Count + 1
    Next
    Report "loop", 1, Total
    Report "loop", 2, Count
    Report "loop", 3, Item
    Do While Count
        Count = Count - 1
        Total = Count
    Loop
    Report "loop", 4, Total
    For Each Item In Row
        If Item = "b" Then Exit For
    Next
    Report "loop", 5, Item
    Leave Row
End Sub

' What the variable of a For Each holds when the loop is left by a jump, and after an array without
' elements.
Private Sub Leave(Row())
    Dim Item, None()
    For Each Item In Row
        If VarType(Item) = 8 Then GoTo Out
    Next
Out:
    Report "loop", 6, Item
    Item = CLng(5)
    On Error GoTo Wrong
    For Each Item In None
        Item = CLng(6)
    Next
    Report "loop", 7, Item
    Exit Sub
Wrong:
    Failed "loop", 7
End Sub

Public Sub Main()
    Open "results.txt" For Output As #1
    Locals
    Modules
    Arrays
    Parameters
    Typed
    Values
    Results
    Members
    Loops
    Close #1
End Sub
