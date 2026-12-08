Attribute VB_Name = "Program"
' Where UBE differs from VB6 (definition 3.4, 3.6, 3.8): 64-bit arithmetic,
' LongLong, silent failure of a statement, failed conditions, the end of a
' For loop whose step overflows, and Exit Loop. VB6 cannot run this program,
' so expected.txt is written by hand.
Option Explicit

Sub Main()
    Dim I As Integer
    Dim L As Long
    Dim B As Byte
    Dim Q As LongLong
    Dim K As Integer
    Dim M As Long
    Dim N As Long
    Dim Smallest As LongLong

    I = 30000
    L = I * 1000
    Show L
    I = I + I
    Show I
    L = 5
    L = L \ 0
    Show L
    L = 7 Mod 0
    Show L
    B = 255
    B = B + 1
    Show B
    L = 2147483647
    Q = L + 1
    ShowLongLong Q
    Q = 9223372036854775807
    Q = Q + 1
    ShowLongLong Q

    If 1 \ 0 = 0 Then Show 1 Else Show 2
    For K = 32760 To 32767 Step 3: Show K: Next
    Show K

    For L = 1 To 3
        For K = 1 To 3
            M = M + 1
            If L = 2 Then Exit Loop
        Next
    Next
    Show M
    Show L

    ShowLongLong &HFFFFFFFFFFFFFFFF
    ShowLongLong 3000000000
    ShowLongLong 2147483647 + 1
    Show 1 \ 0
    Show 99
    Do While 1 \ 0 = 0
        Show 5
    Loop
    Do
        N = N + 1
    Loop Until N \ 0 = 1
    Show N
    Show Not B
    B = 200
    Show Not (B + B)
    Smallest = -9223372036854775807 - 1
    ShowLongLong Smallest \ -1
    ShowLongLong Smallest Mod -1
    ShowLongLong Smallest
    L = AddOne(2147483647)
    Show L
End Sub

Private Function AddOne(ByVal Value As Long) As Long
    AddOne = Value + 1
End Function
