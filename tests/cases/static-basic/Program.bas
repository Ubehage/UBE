Option Explicit
Type Pt
  X As Long
  S As String
End Type
Dim Shadow As Long
Sub Count()
  Static N As Long, T As String
  Dim D As Long
  N = N + 1: T = T & "x": D = D + 1
  WriteLine "Count " & N & " " & T & " " & D
End Sub
Static Sub AllKept()
  Dim A As Long
  Dim B As String
  A = A + 1: B = B & "y"
  WriteLine "AllKept " & A & " " & B
End Sub
Static Function Fn(ByVal P As Long) As Long
  Dim K As Long
  K = K + P
  Fn = Fn + K
End Function
Function Plain() As Long
  Static Calls As Long
  Calls = Calls + 1
  Plain = Calls
End Function
Static Function RetS() As String
  RetS = RetS & "r"
End Function
Sub Arrays()
  Static A(1 To 3) As Long
  Static D() As Long
  Static R As Pt
  Static RA(2) As Pt
  Static SA(1 To 2) As String
  A(1) = A(1) + 1
  ReDim Preserve D(0 To A(1))
  D(A(1)) = A(1) * 10
  R.X = R.X + 1: R.S = R.S & "r"
  RA(2).X = RA(2).X + 10
  SA(2) = SA(2) & "s"
  WriteLine "Arrays " & A(1) & " " & UBound(D) & " " & D(1) & " " & D(UBound(D)) & " " & R.X & " " & R.S & " " & RA(2).X & " " & SA(2)
End Sub
Sub Recurse(ByVal Depth As Long)
  Static Seen As Long
  Seen = Seen + 1
  If Depth > 0 Then Recurse Depth - 1
  WriteLine "Recurse " & Depth & " " & Seen
End Sub
Sub One()
  Static Total As Long
  Total = Total + 1
  WriteLine "One " & Total
End Sub
Sub Two()
  Static Total As Long
  Total = Total + 100
  WriteLine "Two " & Total
End Sub
Sub ShadowIt()
  Static Shadow As Long
  Shadow = Shadow + 5
  WriteLine "ShadowIt " & Shadow
End Sub
Sub InBlock(ByVal B As Boolean)
  If B Then
    Static Inner As Long
    Inner = Inner + 1
  End If
  WriteLine "InBlock " & Inner
End Sub
Sub Bump(ByRef V As Long)
  V = V + 1000
End Sub
Sub ByRefStatic()
  Static V As Long
  Bump V
  WriteLine "ByRefStatic " & V
End Sub
Private Static Sub PrivStatic()
  Dim Q As Long
  Q = Q + 1
  WriteLine "PrivStatic " & Q
End Sub
Static Private Sub StaticPriv()
  Dim Q As Long
  Q = Q + 1
  WriteLine "StaticPriv " & Q
End Sub
Public Static Function PubStatic() As String
  Dim W As String
  W = W & "w"
  PubStatic = W
End Function
Sub ForStatic()
  Static I As Long
  For I = I To I + 1
  Next I
  WriteLine "ForStatic " & I
End Sub
Sub Main()
  Count
  Count
  Count
  AllKept
  AllKept
  WriteLine "Fn " & Fn(1) & " " & Fn(1) & " " & Fn(2)
  WriteLine "Plain " & Plain & " " & Plain
  WriteLine "RetS " & RetS & " " & RetS
  Arrays
  Arrays
  Recurse 2
  One
  Two
  One
  Two
  Shadow = 1
  ShadowIt
  ShadowIt
  WriteLine "Shadow " & Shadow
  InBlock False
  InBlock True
  InBlock False
  ByRefStatic
  ByRefStatic
  PrivStatic
  PrivStatic
  StaticPriv
  StaticPriv
  WriteLine "PubStatic " & PubStatic & " " & PubStatic
  ForStatic
  ForStatic
  Static M As Long: M = M + 2: WriteLine "M " & M
End Sub
