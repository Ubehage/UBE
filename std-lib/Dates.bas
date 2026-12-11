Attribute VB_Name = "Dates"
'VB6's dates (VBA.DateTime), as UBE library code. A Date is a Double: the days since 1899-12-30, its fraction
'the time of day (before 1899-12-30 the time is taken away: -1.25 is 1899-12-29 06:00:00). As text a Date is
'written and read as ISO, the same on every PC (owner, 2026-12-11; VB6 uses the regional settings): the compiler
'calls StringFromDate and StringToDate.
Option Explicit

'Returns a Date as a new String, as VB6 writes it but in ISO: "2026-12-11 14:30:05", the date alone when the
'time is 0, the time alone ("14:30:05") on 1899-12-30. The time is rounded to whole seconds, halves up, and a
'whole day of it moves to the next day, but not past 9999-12-31 (VB6, measured 2026-12-11).
Private Function StringFromDate(ByVal Value As Double) As String
  Dim Day As Long
  Dim Fraction As Double
  Dim Scaled As Double
  Dim Seconds As Long
  Dim Year As Long
  Dim Month As Long
  Dim DayOfMonth As Long

  'The whole days toward zero (storing a Double in a Long rounds it), and the size of the rest.
  Day = Value
  If ((Value >= 0) And (Day > Value)) Then Day = (Day - 1)
  If ((Value < 0) And (Day < Value)) Then Day = (Day + 1)
  Fraction = (Value - Day)
  If (Fraction < 0) Then Fraction = -Fraction
  'Rounded to the second, halves up.
  Scaled = ((Fraction * 86400) + 0.5)
  Seconds = Scaled
  If (Seconds > Scaled) Then Seconds = (Seconds - 1)
  If (Seconds >= 86400) Then
    If (Day < 2958465) Then
      Day = (Day + 1)
      Seconds = 0
    Else
      Seconds = 86399
    End If
  End If
  If (Day = 0) Then
    StringFromDate = DateTimeText(Seconds)
    Exit Function
  End If
  DateFromDay Day, Year, Month, DayOfMonth
  StringFromDate = DateDigits(Year, 4) & "-" & DateDigits(Month, 2) & "-" & DateDigits(DayOfMonth, 2)
  If (Seconds > 0) Then StringFromDate = StringFromDate & " " & DateTimeText(Seconds)
End Function

'Returns a String read as a Date (VB6: storing a String in a Date, CDate): an ISO date ("2026-12-11", the month
'and day with one or two digits), maybe followed by spaces and a time ("14:30:05" or "14:30"), or a time alone,
'with spaces around. Anything else, and a date or time that does not exist, is error 13 (Type mismatch).
Private Function StringToDate(ByVal Text As LongPtr) As Double
  Dim Length As LongLong
  Dim Position As LongLong
  Dim First As Long
  Dim Count As Long
  Dim Year As Long
  Dim Month As Long
  Dim DayOfMonth As Long
  Dim Days As Long
  Dim Hour As Long
  Dim Minute As Long
  Dim Second As Long
  Dim HasTime As Boolean
  Dim Fraction As Double

  If (Text = 0) Then Err.Raise 13
  Call PlatformCopy(VarPtr(Length), (Text - 8), 8)
  'Spaces at the end are left out; Position walks the text (0 is the first character).
  Do While (Length > 0)
    If (DateCode(Text, (Length - 1), Length) <> 32) Then Exit Do
    Length = (Length - 1)
  Loop
  DateSkipSpaces Text, Length, Position
  First = DateNumber(Text, Length, Position, Count)
  If (Count = 0) Then Err.Raise 13
  If (DateCode(Text, Position, Length) = 45) Then
    'Year-month-day.
    If (Count <> 4) Then Err.Raise 13
    Year = First
    Position = (Position + 1)
    Month = DateNumber(Text, Length, Position, Count)
    If ((Count = 0) Or (Count > 2)) Then Err.Raise 13
    If (DateCode(Text, Position, Length) <> 45) Then Err.Raise 13
    Position = (Position + 1)
    DayOfMonth = DateNumber(Text, Length, Position, Count)
    If ((Count = 0) Or (Count > 2)) Then Err.Raise 13
    If ((Year < 100) Or Not IsDateDay(Year, Month, DayOfMonth)) Then Err.Raise 13
    Days = DateDayNumber(Year, Month, DayOfMonth)
    If (Position < Length) Then
      If (DateCode(Text, Position, Length) <> 32) Then Err.Raise 13
      DateSkipSpaces Text, Length, Position
      Hour = DateNumber(Text, Length, Position, Count)
      If (Count = 0) Then Err.Raise 13
      HasTime = True
    End If
  Else
    Hour = First
    HasTime = True
  End If
  If HasTime Then
    If ((Count > 2) Or (DateCode(Text, Position, Length) <> 58)) Then Err.Raise 13
    Position = (Position + 1)
    Minute = DateNumber(Text, Length, Position, Count)
    If ((Count = 0) Or (Count > 2)) Then Err.Raise 13
    If (DateCode(Text, Position, Length) = 58) Then
      Position = (Position + 1)
      Second = DateNumber(Text, Length, Position, Count)
      If ((Count = 0) Or (Count > 2)) Then Err.Raise 13
    End If
    If ((Hour > 23) Or (Minute > 59) Or (Second > 59)) Then Err.Raise 13
  End If
  If (Position < Length) Then Err.Raise 13
  'As the compiler works out a date written in a program (modDate.DateBits).
  Fraction = ((((Hour * 3600) + (Minute * 60)) + Second) / 86400)
  If (Days < 0) Then
    StringToDate = (Days - Fraction)
  Else
    StringToDate = (Days + Fraction)
  End If
End Function

'Returns a time of day (Seconds since midnight) as "hh:mm:ss".
Private Function DateTimeText(ByVal Seconds As Long) As String
  DateTimeText = DateDigits((Seconds \ 3600), 2) & ":" & DateDigits(((Seconds \ 60) Mod 60), 2) & ":" & DateDigits((Seconds Mod 60), 2)
End Function

'Returns a number (0 or more) with zeros before it to make Count digits.
Private Function DateDigits(ByVal Number As Long, ByVal Count As Long) As String
  DateDigits = CStr(Number)
  Do While (Len(DateDigits) < Count)
    DateDigits = "0" & DateDigits
  Loop
End Function

'Works out the year, month and day of the month of a day (days since 1899-12-30, from year 100 to 9999).
Private Sub DateFromDay(ByVal Day As Long, ByRef Year As Long, ByRef Month As Long, ByRef DayOfMonth As Long)
  Dim Count As Long
  Dim Era As Long
  Dim InEra As Long
  Dim YearOfEra As Long
  Dim DayOfYear As Long
  Dim Shifted As Long

  'Days from 0000-03-01, in eras of 400 years; years counted from March, so the leap day is the last.
  Count = (Day + 693899)
  Era = (Count \ 146097)
  InEra = (Count - (Era * 146097))
  YearOfEra = ((((InEra - (InEra \ 1460)) + (InEra \ 36524)) - (InEra \ 146096)) \ 365)
  DayOfYear = (InEra - (((YearOfEra * 365) + (YearOfEra \ 4)) - (YearOfEra \ 100)))
  Shifted = (((DayOfYear * 5) + 2) \ 153)
  DayOfMonth = ((DayOfYear - (((Shifted * 153) + 2) \ 5)) + 1)
  If (Shifted < 10) Then Month = (Shifted + 3) Else Month = (Shifted - 9)
  Year = (YearOfEra + (Era * 400))
  If (Month <= 2) Then Year = (Year + 1)
End Sub

'Returns the number of days from 1899-12-30 to a day of the Gregorian calendar (year 100 to 9999).
Private Function DateDayNumber(ByVal Year As Long, ByVal Month As Long, ByVal DayOfMonth As Long) As Long
  Dim Shifted As Long
  Dim DayOfYear As Long

  'Years counted from March, so the leap day is the last day of the year (days from 0000-03-01).
  Shifted = Year
  If (Month <= 2) Then Shifted = (Shifted - 1)
  If (Month > 2) Then
    DayOfYear = ((((153 * (Month - 3)) + 2) \ 5) + (DayOfMonth - 1))
  Else
    DayOfYear = ((((153 * (Month + 9)) + 2) \ 5) + (DayOfMonth - 1))
  End If
  DateDayNumber = (((((Shifted * 365) + (Shifted \ 4)) - (Shifted \ 100)) + (Shifted \ 400)) + DayOfYear) - 693899
End Function

'Tells whether a day exists in a month of a year (1 to 9999) of the Gregorian calendar.
Private Function IsDateDay(ByVal Year As Long, ByVal Month As Long, ByVal DayOfMonth As Long) As Boolean
  Dim Last As Long

  If ((Year > 9999) Or (Month < 1) Or (Month > 12) Or (DayOfMonth < 1)) Then Exit Function
  Select Case Month
    Case 4, 6, 9, 11
      Last = 30
    Case 2
      If ((((Year Mod 4) = 0) And ((Year Mod 100) <> 0)) Or ((Year Mod 400) = 0)) Then Last = 29 Else Last = 28
    Case Else
      Last = 31
  End Select
  IsDateDay = (DayOfMonth <= Last)
End Function

'Returns the character (UTF-16 code unit) of a String at Position (0 is the first), or 0 at or past Length.
Private Function DateCode(ByVal Text As LongPtr, ByVal Position As LongLong, ByVal Length As LongLong) As Long
  Dim Code As Integer

  If (Position >= Length) Then Exit Function
  Call PlatformCopy(VarPtr(Code), (Text + (Position * 2)), 2)
  DateCode = (Code And 65535)
End Function

'Moves Position past the spaces of a String (Length characters).
Private Sub DateSkipSpaces(ByVal Text As LongPtr, ByVal Length As LongLong, ByRef Position As LongLong)
  Do While (DateCode(Text, Position, Length) = 32)
    Position = (Position + 1)
  Loop
End Sub

'Returns the value of the decimal digits of a String (Length characters) from Position on, moves Position past
'them and sets Count to their number (only the first 5 count in the value: no part of a date has more).
Private Function DateNumber(ByVal Text As LongPtr, ByVal Length As LongLong, ByRef Position As LongLong, ByRef Count As Long) As Long
  Dim Code As Long

  Count = 0
  Do
    Code = DateCode(Text, Position, Length)
    If ((Code < 48) Or (Code > 57)) Then Exit Do
    If (Count < 5) Then DateNumber = ((DateNumber * 10) + (Code - 48))
    Count = (Count + 1)
    Position = (Position + 1)
  Loop
End Function
