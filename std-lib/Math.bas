Attribute VB_Name = "Math"
'VB6's functions on numbers (VBA.Math, and CDbl, CSng and CInt of VBA.Conversion), as UBE library code. The
'Public ones take whole numbers (LongLong); for a Single or Double the compiler calls the version for that type
'instead (AbsDouble, AbsSingle and the like), which keeps the fraction and gives that type, as VB6 does. Round of
'a Single or Double is in Strings (StringRoundDouble), beside the decimal digits it works on.
Option Explicit

'Returns a number without its sign (VB6: Abs). The smallest LongLong has no positive counterpart: error 6
'(Overflow), raised so the caller's statement fails.
Public Function Abs(ByVal Number As LongLong) As LongLong
  If (Number >= 0) Then
    Abs = Number
  ElseIf (Number = (-9223372036854775807 - 1)) Then
    Err.Raise 6
  Else
    Abs = -Number
  End If
End Function

'Returns the sign of a number: -1, 0 or 1 (VB6: Sgn, an Integer).
Public Function Sgn(ByVal Number As LongLong) As Integer
  If (Number > 0) Then
    Sgn = 1
  ElseIf (Number < 0) Then
    Sgn = -1
  End If
End Function

'Returns the whole part of a whole number: the number itself (VB6: Int).
Public Function Int(ByVal Number As LongLong) As LongLong
  Int = Number
End Function

'Returns the whole part of a whole number: the number itself (VB6: Fix).
Public Function Fix(ByVal Number As LongLong) As LongLong
  Fix = Number
End Function

'Returns a whole number rounded to Decimals places after the point: the number itself (VB6: Round). Decimals
'below 0 or above 22 is error 5 (Invalid procedure call, VB6).
Public Function Round(ByVal Number As LongLong, Optional ByVal Decimals As Long = 0) As LongLong
  If ((Decimals < 0) Or (Decimals > 22)) Then Err.Raise 5
  Round = Number
End Function

'Returns a number as a Double (VB6: CDbl). A String is read as a Double; one too large for a LongLong as a
'whole number is error 6 before the call.
Public Function CDbl(ByVal Number As Double) As Double
  CDbl = Number
End Function

'Returns a number as a Single (VB6: CSng): one too large for a Single is error 6 before the call, one too small
'is 0.
Public Function CSng(ByVal Number As Single) As Single
  CSng = Number
End Function

'Returns a number as an Integer (VB6: CInt), a fraction rounded half to even (CInt(2.5) is 2, CInt(3.5) is 4).
'One outside -32768 to 32767 after rounding is error 6 (Overflow).
Public Function CInt(ByVal Number As Double) As Integer
  If Not ((Number >= -32768.5) And (Number < 32767.5)) Then Err.Raise 6
  CInt = Number
End Function

'Returns a Double without its sign (Abs of a Double).
Private Function AbsDouble(ByVal Number As Double) As Double
  If (Number < 0) Then AbsDouble = -Number Else AbsDouble = Number
End Function

'Returns a Single without its sign (Abs of a Single).
Private Function AbsSingle(ByVal Number As Single) As Single
  If (Number < 0) Then AbsSingle = -Number Else AbsSingle = Number
End Function

'Returns the sign of a Double: -1, 0 or 1 (Sgn of a Double, an Integer).
Private Function SgnDouble(ByVal Number As Double) As Integer
  If (Number > 0) Then
    SgnDouble = 1
  ElseIf (Number < 0) Then
    SgnDouble = -1
  End If
End Function

'Returns the sign of a Single: -1, 0 or 1 (Sgn of a Single, an Integer).
Private Function SgnSingle(ByVal Number As Single) As Integer
  If (Number > 0) Then
    SgnSingle = 1
  ElseIf (Number < 0) Then
    SgnSingle = -1
  End If
End Function

'Returns a Double without its fraction, cut toward 0 (Fix of a Double: Fix(-2.5) is -2). From 2^52 up a Double
'has no fraction. Below it, adding and taking away 2^52 rounds to a whole number (half to even); one above the
'size is 1 too large.
Private Function FixDouble(ByVal Number As Double) As Double
  Dim Size As Double
  Dim Whole As Double

  If (Number < 0) Then Size = -Number Else Size = Number
  If Not (Size < 4503599627370496#) Then
    FixDouble = Number
    Exit Function
  End If
  Whole = ((Size + 4503599627370496#) - 4503599627370496#)
  If (Whole > Size) Then Whole = (Whole - 1)
  If (Number < 0) Then FixDouble = -Whole Else FixDouble = Whole
End Function

'Returns a Single without its fraction, cut toward 0 (Fix of a Single).
Private Function FixSingle(ByVal Number As Single) As Single
  FixSingle = FixDouble(Number)
End Function

'Returns the largest whole number not above a Double (Int of a Double: Int(-2.5) is -3).
Private Function IntDouble(ByVal Number As Double) As Double
  Dim Whole As Double

  Whole = FixDouble(Number)
  If (Number < Whole) Then Whole = (Whole - 1)
  IntDouble = Whole
End Function

'Returns the largest whole number not above a Single (Int of a Single).
Private Function IntSingle(ByVal Number As Single) As Single
  IntSingle = IntDouble(Number)
End Function
