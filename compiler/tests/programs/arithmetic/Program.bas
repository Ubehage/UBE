Attribute VB_Name = "Program"
' Operators, precedence, number literals and the kinds of results, with
' values that VB6 and UBE work out alike.
Option Explicit

Sub Main()
    Dim A As Long
    Dim B As Long
    Dim I As Integer
    Dim Y As Byte
    Dim T As Boolean

    A = 17
    B = 5
    Show A + B
    Show A - B
    Show A * B
    Show A \ B
    Show A Mod B
    Show -A \ B
    Show -A Mod B
    Show A Mod -B
    Show 2 + 3 * 4 - 6 \ 4
    Show (2 + 3) * 4
    Show 7 Mod 3 * 2
    Show 10 \ 3 * 2
    Show -2 + 5
    Show 2 - -3
    I = 300
    Show I * 10

    Show &HFF
    Show &HFFFF
    Show &H8000
    Show &H8000&
    Show &O17
    Show &HFFFFFFFF
    Show &H7FFFFFFF
    Show 2147483647
    Show -2147483647 - 1

    Show A > B
    Show A = B
    Show A <> B
    Show A <= 17
    Show A >= 18
    Show A < B

    Show 12 And 10
    Show 12 Or 10
    Show 12 Xor 10
    Show Not 0
    Show Not 5
    Y = 5
    Show Not Y
    Show 12 Eqv 10
    Show 12 Imp 10
    Show 3 > 2 And 2 > 1
    Show Not 3 > 2

    T = True
    Show T
    Show T + 1
    Show Not T
    T = 5
    Show T
    T = 0
    Show T
    Y = 255
    Show Y
    Show -Y
    I = -32768
    Show I
    I = 32767
    Show I
End Sub
