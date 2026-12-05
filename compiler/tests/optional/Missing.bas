Attribute VB_Name = "Missing"
' Leaves out and gives the arguments of Optional parameters that are a Variant, and writes what
' IsMissing tells and what each parameter holds, or the number of the error, as one line of
' results.txt. The same file is built by Visual Basic 6 (missing-vb6-probe.ps1) and by the compiler
' (missing-check.ps1).
Option Explicit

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
    ElseIf Kind < 2 Or Kind = 10 Then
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

Private Function Told(Optional ByVal V As Variant) As Boolean
    Told = IsMissing(V)
End Function

Private Function Bare(Optional V) As Boolean
    Bare = IsMissing(V)
End Function

Private Function Kind(Optional ByVal V As Variant) As Long
    Kind = VarType(V)
End Function

Private Function WithDefault(Optional ByVal V As Variant = 5) As Variant
    If IsMissing(V) Then
        WithDefault = "missing"
    Else
        WithDefault = V
    End If
End Function

Private Function TextDefault(Optional V = "none")
    TextDefault = V
End Function

Private Function NullDefault(Optional ByVal V As Variant = Null) As Variant
    NullDefault = V
End Function

Private Function EmptyDefault(Optional ByVal V As Variant = Empty) As Boolean
    EmptyDefault = IsMissing(V)
End Function

Private Function Typed(Optional ByVal L As Long) As Boolean
    Typed = IsMissing(L)
End Function

Private Function Middle(ByVal A As Long, Optional B, Optional ByVal C As Variant) As String
    Dim R As String
    R = A
    If IsMissing(B) Then
        R = R & "-"
    Else
        R = R & B
    End If
    If IsMissing(C) Then
        R = R & "-"
    Else
        R = R & C
    End If
    Middle = R
End Function

' Hands its own parameter on, given or not.
Private Function Onward(Optional V) As Boolean
    Onward = Bare(V)
End Function

Private Function OnwardByValue(Optional ByVal V As Variant) As Boolean
    OnwardByValue = Told(V)
End Function

' Gives a parameter that was left out a value.
Private Function Filled(Optional V) As Variant
    If IsMissing(V) Then V = CLng(9)
    Filled = V
End Function

Private Sub Asked()
    Dim V As Variant, L As Long
    Report "asked", 1, Told()
    Report "asked", 2, Told(CLng(1))
    Report "asked", 3, Told(Empty)
    Report "asked", 4, Told(Null)
    Report "asked", 5, Told(V)
    Report "asked", 6, Bare()
    Report "asked", 7, Bare(V)
    Report "asked", 8, Bare("text")
    Report "asked", 9, Typed()
    Report "asked", 10, Typed(3)
    Report "asked", 11, IsMissing(V)
    Report "asked", 12, IsMissing(L)
    Report "asked", 13, IsMissing(CLng(4))
    Report "asked", 14, CLng(Kind())
    Report "asked", 15, CLng(Kind(2.5))
End Sub

Private Sub Defaults()
    Report "default", 1, WithDefault()
    Report "default", 2, WithDefault("given")
    Report "default", 3, TextDefault()
    Report "default", 4, TextDefault(CLng(7))
    Report "default", 5, NullDefault()
    Report "default", 6, NullDefault(CLng(1))
    Report "default", 7, EmptyDefault()
End Sub

Private Sub Places()
    Report "place", 1, Middle(1)
    Report "place", 2, Middle(1, CLng(2))
    Report "place", 3, Middle(1, , CLng(3))
    Report "place", 4, Middle(1, "b", "c")
    Report "place", 5, Onward()
    Report "place", 6, Onward(CLng(5))
    Report "place", 7, OnwardByValue()
    Report "place", 8, OnwardByValue("x")
    Report "place", 9, Filled()
    Report "place", 10, Filled("own")
End Sub

' What a value that was left out is when it is used as a value.
Private Sub Used(ByVal Which As Long, Optional ByVal V As Variant)
    Dim L As Long, T As String, R As Variant
    On Error GoTo Wrong
    Select Case Which
    Case 1
        L = V
        R = L
    Case 2
        T = V
        R = T
    Case 3: R = V + 1
    Case 4: R = V & "x"
    Case 5: R = (V = 0)
    Case 6: R = IsEmpty(V)
    Case 7: R = IsNull(V)
    Case 8
        R = "no"
        If V Then R = "yes"
    Case 9: R = -V
    Case 10: R = CStr(V)
    End Select
    Report "use", Which, R
    Exit Sub
Wrong:
    Failed "use", Which
End Sub

Private Sub Uses()
    Dim K As Long
    For K = 1 To 10
        Used K
    Next
End Sub

Public Sub Main()
    Open "results.txt" For Output As #1
    Asked
    Defaults
    Places
    Uses
    Close #1
End Sub
