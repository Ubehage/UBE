' Arrays passed themselves to ByRef Variant parameters (0.0.181) leave nothing behind: a String() replaced,
' grown, erased and refused (458, 10), elements of a Variant's arrays stored through (Strings, objects, a Variant
' holding an array), and a Variant let go of while its element is passed, 100000 times within 8 MB. The refused
' ones are in Refused; an error anywhere else (7: no memory) is the exit code.
Option Explicit
Dim V As Variant
Function Main() As Long
  Dim I As Long
  Dim F(1 To 3) As String
  Dim D() As String
  Dim W As Variant
  For I = 1 To 100000
    ReDim D(2)
    D(1) = String$(30, "a")
    Replace D
    Grow D
    Clear D
    Clear F
    Refused D, F
    ReDim V(3) As String
    V(2) = String$(20, "b")
    Text V(2)
    ReDim V(1) As Object
    SetObject V(1)
    ReDim V(2) As Variant
    V(1) = D
    Grow V(1)
    W = V
    Drop V(0)
    V = Empty: W = Empty
    If (Err.Number <> 0) Then Main = Err.Number: Exit Function
  Next I
End Function
Sub Replace(P As Variant)
  Dim T(1 To 4) As String
  T(4) = String$(25, "c")
  P = T
End Sub
Sub Grow(P As Variant)
  ReDim Preserve P(1 To 8)
  P(8) = String$(10, "d")
End Sub
Sub Clear(P As Variant)
  P(1) = "e"
  Erase P
End Sub
Sub Refused(P As Variant, Q As Variant)
  Dim T(1 To 2) As String
  On Error Resume Next
  P = String$(5, "f")
  Q = T
  Err.Clear
End Sub
Sub Text(P As Variant)
  P = P & String$(15, "g")
End Sub
Sub SetObject(P As Variant)
  Set P = New Thing
End Sub
Sub Drop(P As Variant)
  V = 5
  P = String$(12, "h")
End Sub
