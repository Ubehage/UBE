Attribute VB_Name = "Decimals"
'VB6's Decimal (a Variant's subtype 14, vbDecimal; since 0.0.271): a whole number of at most 96 bits, its sign,
'and a scale from 0 to 28 that says how many of its digits come after the point. The routines here work on a
'Decimal as its digits with the sign in a Long128 (Number, at most 79228162514264337593543950335 in size) and its
'scale; Variants keeps it in a Variant (VariantDecimal, VariantDecimalBits) and makes one (CDec). Their rules were
'measured with VB6 (2026-12-19).
Option Explicit

'Returns 10 to the power Places (0 to 38) as a Long128.
Public Function DecimalPower(ByVal Places As Long) As Long128
  Dim Index As Long

  DecimalPower = 1
  For Index = 1 To Places
    DecimalPower = (DecimalPower * 10)
  Next Index
End Function

'Returns a Decimal (Number at Scale places) as CStr writes it: its digits with a point before the last Scale of
'them, the zeros at the end left out (and the point when nothing follows it), a 0 before the point when nothing
'else is there, and a minus sign when it is below 0 (VB6: CDec(CCur(2.5)) is "2.5"). Always "." as the point
'(owner, 2026-12-10). Without memory: error 7.
Public Function DecimalText(ByVal Number As Long128, ByVal Scale As Long) As String
  Dim Digits As String
  Dim Whole As String
  Dim Part As String
  Dim Cut As Long

  On Error GoTo Failed
  If (Number < 0) Then Digits = CStr(-Number) Else Digits = CStr(Number)
  If (Scale > 0) Then
    If (Len(Digits) <= Scale) Then Digits = (String$(((Scale - Len(Digits)) + 1), "0") & Digits)
    Whole = Left$(Digits, (Len(Digits) - Scale))
    Cut = Scale
    Do While (Cut > 0)
      If (Mid$(Digits, ((Len(Digits) - Scale) + Cut), 1) <> "0") Then Exit Do
      Cut = (Cut - 1)
    Loop
    If (Cut > 0) Then
      Part = Mid$(Digits, ((Len(Digits) - Scale) + 1), Cut)
      Digits = (Whole & "." & Part)
    Else
      Digits = Whole
    End If
  End If
  If (Number < 0) Then Digits = ("-" & Digits)
  DecimalText = Digits
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Returns a Decimal (Number at Scale places) at Places places: rounded half to even when Places is below Scale
'(VB6 rounds so: CLng(CDec(2.5)) is 2, CCur(CDec(2.00015)) is 2.0002), else with zeros added. A result beyond a
'Long128 is error 6.
Public Function DecimalRound(ByVal Number As Long128, ByVal Scale As Long, ByVal Places As Long) As Long128
  Dim Divisor As Long128
  Dim Rest As Long128

  On Error GoTo Failed
  If (Places >= Scale) Then
    DecimalRound = (Number * DecimalPower(Places - Scale))
    Exit Function
  End If
  Divisor = DecimalPower(Scale - Places)
  DecimalRound = (Number \ Divisor)
  Rest = (Number - (DecimalRound * Divisor))
  If (Rest < 0) Then Rest = -Rest
  Rest = (Rest * 2)
  If ((Rest > Divisor) Or ((Rest = Divisor) And ((DecimalRound And 1) <> 0))) Then
    If (Number < 0) Then DecimalRound = (DecimalRound - 1) Else DecimalRound = (DecimalRound + 1)
  End If
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Returns -1, 0 or 1 as the number First (at FirstScale places, 0 to 28) is below, equal to or above Other (at
'OtherScale places), exactly, for any digits a Long128 holds (so also a Long128 against a Decimal): first their
'whole parts, then what comes after the point, both at 28 places.
Public Function DecimalOrder(ByVal First As Long128, ByVal FirstScale As Long, ByVal Other As Long128, ByVal OtherScale As Long) As Long
  Dim FirstWhole As Long128
  Dim OtherWhole As Long128
  Dim FirstPart As Long128
  Dim OtherPart As Long128

  On Error GoTo Failed
  FirstWhole = (First \ DecimalPower(FirstScale))
  OtherWhole = (Other \ DecimalPower(OtherScale))
  If (FirstWhole < OtherWhole) Then
    DecimalOrder = -1
  ElseIf (FirstWhole > OtherWhole) Then
    DecimalOrder = 1
  Else
    FirstPart = ((First - (FirstWhole * DecimalPower(FirstScale))) * DecimalPower(28 - FirstScale))
    OtherPart = ((Other - (OtherWhole * DecimalPower(OtherScale))) * DecimalPower(28 - OtherScale))
    If (FirstPart < OtherPart) Then
      DecimalOrder = -1
    ElseIf (FirstPart > OtherPart) Then
      DecimalOrder = 1
    End If
  End If
  Exit Function
Failed:
  Err.Raise Err.Number
End Function
