Attribute VB_Name = "modDate"
'Dates written in a program between # signs: reads them and works out the Double a Date holds, as VB6 does
'(measured 2026-12-11): the number of days since 1899-12-30, plus the seconds of the time divided by 86400 (minus
'them before 1899-12-30: #12/29/1899 6:00:00 AM# is -1.25), the division and the sum each rounded as Doubles.
'UBE reads the forms the VB6 IDE writes (#12/11/2026#, #12/11/2026 2:30:05 PM#, #2:30:05 PM#), ISO
'(#2026-12-11 14:30:05#) and 24-hour times (#14:30#), never with a year of one or two digits (#1/1/100#
'is the year 100).
Option Explicit

'Tells whether the text of a number token is a date (it starts with #).
Public Function IsDateText(ByVal Text As String) As Boolean
  IsDateText = (Left$(Text, 1) = "#")
End Function

'Works out the bits of a date token's text (with its # signs) as FloatBits writes a Double. Returns "" and sets
'Bits, or a message when it is no date UBE reads, or a date or time that does not exist.
Public Function DateLiteralValue(ByVal Text As String, ByRef Bits As String) As String
  Dim Inner As String
  Dim Position As Long
  Dim First As String
  Dim YearText As String
  Dim MonthText As String
  Dim DayText As String
  Dim HourText As String
  Dim MinuteText As String
  Dim SecondText As String
  Dim Days As Long
  Dim HourValue As Long
  Dim Rest As String
  Dim HasDate As Boolean

  DateLiteralValue = "A date is written as #12/31/2026#, #12/31/2026 2:30:05 PM#, #2:30:05 PM#, #2026-12-31 14:30:05# or #14:30#; this is " & _
    Text & "."
  If (Len(Text) < 2) Then Exit Function
  Inner = Mid$(Text, 2, (Len(Text) - 2))
  Position = 1
  SkipSpaces Inner, Position
  First = ReadDigits(Inner, Position)
  If ((Len(First) = 0) Or (Len(First) > 4)) Then Exit Function
  Select Case Mid$(Inner, Position, 1)
    Case "/"
      'Month/day/year, as the VB6 IDE writes it.
      MonthText = First
      Position = (Position + 1)
      DayText = ReadDigits(Inner, Position)
      If (Mid$(Inner, Position, 1) <> "/") Then Exit Function
      Position = (Position + 1)
      YearText = ReadDigits(Inner, Position)
      HasDate = True
    Case "-"
      'Year-month-day (ISO).
      If (Len(First) <> 4) Then Exit Function
      YearText = First
      Position = (Position + 1)
      MonthText = ReadDigits(Inner, Position)
      If (Mid$(Inner, Position, 1) <> "-") Then Exit Function
      Position = (Position + 1)
      DayText = ReadDigits(Inner, Position)
      HasDate = True
    Case ":"
      HourText = First
    Case Else
      Exit Function
  End Select
  If HasDate Then
    If ((Len(MonthText) = 0) Or (Len(MonthText) > 2) Or (Len(DayText) = 0) Or (Len(DayText) > 2) Or (Len(YearText) = 0)) Then Exit Function
    If (Len(YearText) > 4) Then
      DateLiteralValue = "A date goes from year 100 to 9999; this is " & Text & "."
      Exit Function
    End If
    'One or two digits VB6 reads by a setting of the PC; three are a year from 100 on, as the IDE writes it.
    If (Len(YearText) < 3) Then
      DateLiteralValue = "The year of a date is written with four digits (#1/1/2030#); VB6 reads a shorter year by a setting of the PC. This is " & _
        Text & "."
      Exit Function
    End If
    If (DigitsValue(YearText) < 100) Then
      DateLiteralValue = "A date goes from year 100 to 9999; this is " & Text & "."
      Exit Function
    End If
    If Not IsDayOfMonth(DigitsValue(YearText), DigitsValue(MonthText), DigitsValue(DayText)) Then
      DateLiteralValue = "The date " & Text & " does not exist."
      Exit Function
    End If
    Days = DayNumber(DigitsValue(YearText), DigitsValue(MonthText), DigitsValue(DayText))
    SkipSpaces Inner, Position
    If (Position <= Len(Inner)) Then
      HourText = ReadDigits(Inner, Position)
      If (Len(HourText) = 0) Then Exit Function
    End If
  End If
  If (Len(HourText) > 0) Then
    'The time: hours, minutes and maybe seconds, then AM or PM or nothing (24 hours).
    If ((Len(HourText) > 2) Or (Mid$(Inner, Position, 1) <> ":")) Then Exit Function
    Position = (Position + 1)
    MinuteText = ReadDigits(Inner, Position)
    If ((Len(MinuteText) = 0) Or (Len(MinuteText) > 2)) Then Exit Function
    SecondText = "0"
    If (Mid$(Inner, Position, 1) = ":") Then
      Position = (Position + 1)
      SecondText = ReadDigits(Inner, Position)
      If ((Len(SecondText) = 0) Or (Len(SecondText) > 2)) Then Exit Function
    End If
    SkipSpaces Inner, Position
    Rest = FoldName(Mid$(Inner, Position))
    Do While (Right$(Rest, 1) = " ")
      Rest = Left$(Rest, (Len(Rest) - 1))
    Loop
    HourValue = DigitsValue(HourText)
    If (Len(Rest) = 0) Then
      If (HourValue > 23) Then HourValue = -1
    ElseIf ((Rest = "am") Or (Rest = "pm")) Then
      If ((HourValue < 1) Or (HourValue > 12)) Then
        HourValue = -1
      ElseIf (HourValue = 12) Then
        If (Rest = "am") Then HourValue = 0
      ElseIf (Rest = "pm") Then
        HourValue = (HourValue + 12)
      End If
    Else
      Exit Function
    End If
    If ((HourValue < 0) Or (DigitsValue(MinuteText) > 59) Or (DigitsValue(SecondText) > 59)) Then
      DateLiteralValue = "The time in " & Text & " does not exist."
      Exit Function
    End If
    Bits = DateBits(Days, (((HourValue * 3600) + (DigitsValue(MinuteText) * 60)) + DigitsValue(SecondText)))
  Else
    If (Position <= Len(Inner)) Then Exit Function
    Bits = DateBits(Days, 0)
  End If
  DateLiteralValue = ""
End Function

'Returns the bits of the Date of a day (days since 1899-12-30) and a time (seconds since midnight), as VB6 works
'it out: the seconds / 86400 as a Double, added to the day (taken away from it before 1899-12-30).
Public Function DateBits(ByVal Days As Long, ByVal Seconds As Long) As String
  Dim Fraction As String
  Dim Result As String

  Call FloatArithmetic("/", FloatFromDecimal(CStr(Seconds), False), FloatFromDecimal("86400", False), False, Fraction)
  If (Days < 0) Then
    Call FloatArithmetic("-", FloatFromDecimal(CStr(Days), False), Fraction, False, Result)
  Else
    Call FloatArithmetic("+", FloatFromDecimal(CStr(Days), False), Fraction, False, Result)
  End If
  DateBits = Result
End Function

'Returns the number of days from 1899-12-30 to a day of the Gregorian calendar (year 100 to 9999).
Public Function DayNumber(ByVal YearValue As Long, ByVal MonthValue As Long, ByVal DayValue As Long) As Long
  Dim Shifted As Long
  Dim DayOfYear As Long

  'Years counted from March, so the leap day is the last day of the year (days from 0000-03-01).
  Shifted = YearValue
  If (MonthValue <= 2) Then Shifted = (Shifted - 1)
  If (MonthValue > 2) Then
    DayOfYear = ((((153 * (MonthValue - 3)) + 2) \ 5) + (DayValue - 1))
  Else
    DayOfYear = ((((153 * (MonthValue + 9)) + 2) \ 5) + (DayValue - 1))
  End If
  DayNumber = (((((Shifted * 365) + (Shifted \ 4)) - (Shifted \ 100)) + (Shifted \ 400)) + DayOfYear) - 693899
End Function

'Tells whether a day exists in a month of a year of the Gregorian calendar.
Private Function IsDayOfMonth(ByVal YearValue As Long, ByVal MonthValue As Long, ByVal DayValue As Long) As Boolean
  Dim Last As Long

  If ((MonthValue < 1) Or (MonthValue > 12) Or (DayValue < 1)) Then Exit Function
  Select Case MonthValue
    Case 4, 6, 9, 11
      Last = 30
    Case 2
      If ((((YearValue Mod 4) = 0) And ((YearValue Mod 100) <> 0)) Or ((YearValue Mod 400) = 0)) Then Last = 29 Else Last = 28
    Case Else
      Last = 31
  End Select
  IsDayOfMonth = (DayValue <= Last)
End Function

'Returns the digits of Text from Position on (and moves Position past them).
Private Function ReadDigits(ByVal Text As String, ByRef Position As Long) As String
  Dim Start As Long

  Start = Position
  Do While (Position <= Len(Text))
    If ((Mid$(Text, Position, 1) < "0") Or (Mid$(Text, Position, 1) > "9")) Then Exit Do
    Position = (Position + 1)
  Loop
  ReadDigits = Mid$(Text, Start, (Position - Start))
End Function

'Moves Position past the spaces in Text.
Private Sub SkipSpaces(ByVal Text As String, ByRef Position As Long)
  Do While (Mid$(Text, Position, 1) = " ")
    Position = (Position + 1)
  Loop
End Sub

'Returns the value of up to 9 decimal digits.
Private Function DigitsValue(ByVal Digits As String) As Long
  Dim Index As Long

  For Index = 1 To Len(Digits)
    DigitsValue = ((DigitsValue * 10) + (AscW(Mid$(Digits, Index, 1)) - 48))
  Next Index
End Function
