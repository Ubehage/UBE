Attribute VB_Name = "Dates"
'VB6's dates (VBA.DateTime), as UBE library code. A Date is a Double: the days since 1899-12-30, its fraction
'the time of day (before 1899-12-30 the time is taken away: -1.25 is 1899-12-29 06:00:00). As text a Date is
'written and read as ISO, the same on every PC (owner, 2026-12-11; VB6 uses the regional settings): the compiler
'calls StringFromDate and StringToDate. The Public functions are VB6's, measured with VB6 (2026-12-11).
Option Explicit

'Returns the year of a Date (VB6: Year): its time rounded to whole seconds first, as all parts of a Date are
'(DateParts), so 2026-12-31 23:59:59.6 is in 2027.
Public Function Year(ByVal D As Date) As Integer
  Dim Days As Long
  Dim Seconds As Long
  Dim CalendarYear As Long
  Dim CalendarMonth As Long
  Dim CalendarDay As Long

  DateParts D, Days, Seconds
  DateFromDay Days, CalendarYear, CalendarMonth, CalendarDay
  Year = CalendarYear
End Function

'Returns the month of a Date, 1 to 12 (VB6: Month).
Public Function Month(ByVal D As Date) As Integer
  Dim Days As Long
  Dim Seconds As Long
  Dim CalendarYear As Long
  Dim CalendarMonth As Long
  Dim CalendarDay As Long

  DateParts D, Days, Seconds
  DateFromDay Days, CalendarYear, CalendarMonth, CalendarDay
  Month = CalendarMonth
End Function

'Returns the day of the month of a Date, 1 to 31 (VB6: Day).
Public Function Day(ByVal D As Date) As Integer
  Dim Days As Long
  Dim Seconds As Long
  Dim CalendarYear As Long
  Dim CalendarMonth As Long
  Dim CalendarDay As Long

  DateParts D, Days, Seconds
  DateFromDay Days, CalendarYear, CalendarMonth, CalendarDay
  Day = CalendarDay
End Function

'Returns the hour of a Date's time, 0 to 23 (VB6: Hour).
Public Function Hour(ByVal D As Date) As Integer
  Dim Days As Long
  Dim Seconds As Long

  DateParts D, Days, Seconds
  Hour = (Seconds \ 3600)
End Function

'Returns the minute of a Date's time, 0 to 59 (VB6: Minute).
Public Function Minute(ByVal D As Date) As Integer
  Dim Days As Long
  Dim Seconds As Long

  DateParts D, Days, Seconds
  Minute = ((Seconds \ 60) Mod 60)
End Function

'Returns the second of a Date's time, 0 to 59 (VB6: Second).
Public Function Second(ByVal D As Date) As Integer
  Dim Days As Long
  Dim Seconds As Long

  DateParts D, Days, Seconds
  Second = (Seconds Mod 60)
End Function

'Returns the day of the week of a Date, 1 to 7, 1 being FirstDayOfWeek (VB6: Weekday): vbSunday (1, without
'it) to vbSaturday (7), or vbUseSystemDayOfWeek (0) for the PC's first day of the week; another is error 5.
Public Function Weekday(ByVal D As Date, Optional ByVal FirstDayOfWeek As Long = 1) As Integer
  Dim Days As Long
  Dim Seconds As Long

  If (FirstDayOfWeek = 0) Then FirstDayOfWeek = PlatformFirstDayOfWeek()
  If ((FirstDayOfWeek < 1) Or (FirstDayOfWeek > 7)) Then Err.Raise 5
  DateParts D, Days, Seconds
  Weekday = DateWeekday(Days, FirstDayOfWeek)
End Function

'Returns the Date of a day (VB6: DateSerial): months over 12 or below 1 are counted into the year first, then
'Day - 1 days are added to the first of that month (DateSerial(2026, 13, 0) is 2026-12-31). The year is taken
'as written (owner, 2026-12-11; VB6 reads 0 to 99 by a setting of the PC): a year below 100 or above 9999 after
'the months, or a day outside the dates, is error 5.
Public Function DateSerial(ByVal Year As Integer, ByVal Month As Integer, ByVal Day As Integer) As Date
  Dim Months As Long
  Dim CalendarYear As Long
  Dim CalendarMonth As Long
  Dim Days As Long

  Months = ((Year * 12) + (Month - 1))
  CalendarYear = (Months \ 12)
  If ((Months Mod 12) < 0) Then CalendarYear = (CalendarYear - 1)
  CalendarMonth = ((Months - (CalendarYear * 12)) + 1)
  If ((CalendarYear < 100) Or (CalendarYear > 9999)) Then Err.Raise 5
  Days = (DateDayNumber(CalendarYear, CalendarMonth, 1) + (Day - 1))
  If ((Days < -657434) Or (Days > 2958465)) Then Err.Raise 5
  DateSerial = Days
End Function

'Returns the Date of a time (VB6: TimeSerial): all its seconds divided by 86400, so it may be over a day or
'below 0 (TimeSerial(-1, 0, 0) is -0.04166..., as in VB6).
Public Function TimeSerial(ByVal Hour As Integer, ByVal Minute As Integer, ByVal Second As Integer) As Date
  TimeSerial = ((((Hour * 3600) + (Minute * 60)) + Second) / 86400)
End Function

'Returns a value as a Date (VB6: CDate): a number as it is (error 6 outside the dates), a String read as ISO
'(error 13 otherwise), True as -1; the conversion is made before the call.
Public Function CDate(ByVal D As Date) As Date
  CDate = D
End Function

'Returns the date of a String read as a Date, without its time (VB6: DateValue; "1899-12-29 06:00" is -1). A
'Date passed is its text, a number too, so DateValue(46367.6) is error 13, as in VB6.
Public Function DateValue(ByVal Text As String) As Date
  Dim Value As Double

  'A library error is raised, so the caller's statement fails as in VB6 (a failed conversion here would only
  'skip its own statement).
  If Not DateRead(StrPtr(Text), Value) Then Err.Raise 13
  DateValue = DateWholeDays(Value)
End Function

'Returns the time of a String read as a Date, without its date, in whole seconds: always from 0 to below 1
'(VB6: TimeValue; "1899-12-29 06:00" is 0.25).
Public Function TimeValue(ByVal Text As String) As Date
  Dim Value As Double
  Dim Days As Long
  Dim Seconds As Long

  If Not DateRead(StrPtr(Text), Value) Then Err.Raise 13
  DateParts Value, Days, Seconds
  TimeValue = (Seconds / 86400)
End Function

'Tells whether a String can be read as a Date (VB6: IsDate): ISO, as StringToDate reads it. A Date passed is
'its text (True), a number too (False).
Public Function IsDate(ByVal Text As String) As Boolean
  Dim Value As Double

  IsDate = DateRead(StrPtr(Text), Value)
End Function

'Returns a Date as a new String, as VB6 writes it but in ISO: "2026-12-11 14:30:05", the date alone when the
'time is 0, the time alone ("14:30:05") on 1899-12-30. The time is rounded to whole seconds, halves up, and a
'whole day of it moves to the next day, but not past 9999-12-31 (VB6, measured 2026-12-11).
Private Function StringFromDate(ByVal Value As Double) As String
  Dim Days As Long
  Dim Seconds As Long
  Dim CalendarYear As Long
  Dim CalendarMonth As Long
  Dim CalendarDay As Long

  DateParts Value, Days, Seconds
  If (Days = 0) Then
    StringFromDate = DateTimeText(Seconds)
    Exit Function
  End If
  DateFromDay Days, CalendarYear, CalendarMonth, CalendarDay
  StringFromDate = DateDigits(CalendarYear, 4) & "-" & DateDigits(CalendarMonth, 2) & "-" & DateDigits(CalendarDay, 2)
  If (Seconds > 0) Then StringFromDate = StringFromDate & " " & DateTimeText(Seconds)
End Function

'Returns a String read as a Date (VB6: storing a String in a Date, CDate): an ISO date ("2026-12-11", the month
'and day with one or two digits), maybe followed by spaces and a time ("14:30:05" or "14:30"), or a time alone,
'with spaces around. Anything else, and a date or time that does not exist, is error 13 (Type mismatch).
Private Function StringToDate(ByVal Text As LongPtr) As Double
  Dim Value As Double

  If Not DateRead(Text, Value) Then Err.Raise 13
  StringToDate = Value
End Function

'Reads a String (Text: its address, 0 for the empty one) as StringToDate does: returns True and sets Value, or
'False when it is no date.
Private Function DateRead(ByVal Text As LongPtr, ByRef Value As Double) As Boolean
  Dim Length As LongLong
  Dim Position As LongLong
  Dim First As Long
  Dim Count As Long
  Dim CalendarYear As Long
  Dim CalendarMonth As Long
  Dim CalendarDay As Long
  Dim Days As Long
  Dim Hours As Long
  Dim Minutes As Long
  Dim Seconds As Long
  Dim HasTime As Boolean
  Dim Fraction As Double

  If (Text = 0) Then Exit Function
  Call PlatformCopy(VarPtr(Length), (Text - 8), 8)
  'Spaces at the end are left out; Position walks the text (0 is the first character).
  Do While (Length > 0)
    If (DateCode(Text, (Length - 1), Length) <> 32) Then Exit Do
    Length = (Length - 1)
  Loop
  DateSkipSpaces Text, Length, Position
  First = DateNumber(Text, Length, Position, Count)
  If (Count = 0) Then Exit Function
  If (DateCode(Text, Position, Length) = 45) Then
    'Year-month-day.
    If (Count <> 4) Then Exit Function
    CalendarYear = First
    Position = (Position + 1)
    CalendarMonth = DateNumber(Text, Length, Position, Count)
    If ((Count = 0) Or (Count > 2)) Then Exit Function
    If (DateCode(Text, Position, Length) <> 45) Then Exit Function
    Position = (Position + 1)
    CalendarDay = DateNumber(Text, Length, Position, Count)
    If ((Count = 0) Or (Count > 2)) Then Exit Function
    If ((CalendarYear < 100) Or Not IsDateDay(CalendarYear, CalendarMonth, CalendarDay)) Then Exit Function
    Days = DateDayNumber(CalendarYear, CalendarMonth, CalendarDay)
    If (Position < Length) Then
      If (DateCode(Text, Position, Length) <> 32) Then Exit Function
      DateSkipSpaces Text, Length, Position
      Hours = DateNumber(Text, Length, Position, Count)
      If (Count = 0) Then Exit Function
      HasTime = True
    End If
  Else
    Hours = First
    HasTime = True
  End If
  If HasTime Then
    If ((Count > 2) Or (DateCode(Text, Position, Length) <> 58)) Then Exit Function
    Position = (Position + 1)
    Minutes = DateNumber(Text, Length, Position, Count)
    If ((Count = 0) Or (Count > 2)) Then Exit Function
    If (DateCode(Text, Position, Length) = 58) Then
      Position = (Position + 1)
      Seconds = DateNumber(Text, Length, Position, Count)
      If ((Count = 0) Or (Count > 2)) Then Exit Function
    End If
    If ((Hours > 23) Or (Minutes > 59) Or (Seconds > 59)) Then Exit Function
  End If
  If (Position < Length) Then Exit Function
  'As the compiler works out a date written in a program (modDate.DateBits).
  Fraction = ((((Hours * 3600) + (Minutes * 60)) + Seconds) / 86400)
  If (Days < 0) Then
    Value = (Days - Fraction)
  Else
    Value = (Days + Fraction)
  End If
  DateRead = True
End Function

'Splits a Date into its day (days since 1899-12-30) and the seconds of its time, rounded to whole seconds; a
'whole day of them moves to the next day, but not past 9999-12-31 (23:59:59 then). Every part of a Date and
'its text come from here. Rounded as VB6 does (measured 2026-12-11, 105 random dates of 105): half a second is
'added to the Double, away from zero, and the result cut to whole seconds, so a time a hair under a half that
'this addition rounds up goes up. Day(0.999995) is 31 and Day(-1.99999999) is 30 (the next day, also before
'1899-12-30).
Private Sub DateParts(ByVal Value As Double, ByRef Days As Long, ByRef Seconds As Long)
  Dim Rounded As Double
  Dim RoundedDays As Long
  Dim Fraction As Double
  Dim Scaled As Double

  Days = DateWholeDays(Value)
  If (Value < 0) Then
    Rounded = (Value - (0.5 / 86400))
  Else
    Rounded = (Value + (0.5 / 86400))
  End If
  RoundedDays = DateWholeDays(Rounded)
  If (RoundedDays <> Days) Then
    Seconds = 86400
  Else
    Fraction = (Rounded - Days)
    If (Fraction < 0) Then Fraction = -Fraction
    'Cut to whole seconds (storing a Double in a Long rounds it).
    Scaled = (Fraction * 86400)
    Seconds = Scaled
    If (Seconds > Scaled) Then Seconds = (Seconds - 1)
  End If
  If (Seconds >= 86400) Then
    If (Days < 2958465) Then
      Days = (Days + 1)
      Seconds = 0
    Else
      Seconds = 86399
    End If
  End If
End Sub

'Returns the whole days of a Date, toward zero (-1.25 is -1: 1899-12-29).
Private Function DateWholeDays(ByVal Value As Double) As Long
  'Storing a Double in a Long rounds it.
  DateWholeDays = Value
  If ((Value >= 0) And (DateWholeDays > Value)) Then DateWholeDays = (DateWholeDays - 1)
  If ((Value < 0) And (DateWholeDays < Value)) Then DateWholeDays = (DateWholeDays + 1)
End Function

'Returns the day of the week of a day (days since 1899-12-30, a Saturday), 1 to 7 from FirstDayOfWeek (1 Sunday
'to 7 Saturday).
Private Function DateWeekday(ByVal Days As Long, ByVal FirstDayOfWeek As Long) As Long
  Dim Shifted As Long

  Shifted = (((Days + 6) - (FirstDayOfWeek - 1)) Mod 7)
  If (Shifted < 0) Then Shifted = (Shifted + 7)
  DateWeekday = (Shifted + 1)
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
Private Sub DateFromDay(ByVal Days As Long, ByRef CalendarYear As Long, ByRef CalendarMonth As Long, ByRef CalendarDay As Long)
  Dim Count As Long
  Dim Era As Long
  Dim InEra As Long
  Dim YearOfEra As Long
  Dim DayOfYear As Long
  Dim Shifted As Long

  'Days from 0000-03-01, in eras of 400 years; years counted from March, so the leap day is the last.
  Count = (Days + 693899)
  Era = (Count \ 146097)
  InEra = (Count - (Era * 146097))
  YearOfEra = ((((InEra - (InEra \ 1460)) + (InEra \ 36524)) - (InEra \ 146096)) \ 365)
  DayOfYear = (InEra - (((YearOfEra * 365) + (YearOfEra \ 4)) - (YearOfEra \ 100)))
  Shifted = (((DayOfYear * 5) + 2) \ 153)
  CalendarDay = ((DayOfYear - (((Shifted * 153) + 2) \ 5)) + 1)
  If (Shifted < 10) Then CalendarMonth = (Shifted + 3) Else CalendarMonth = (Shifted - 9)
  CalendarYear = (YearOfEra + (Era * 400))
  If (CalendarMonth <= 2) Then CalendarYear = (CalendarYear + 1)
End Sub

'Returns the number of days from 1899-12-30 to a day of the Gregorian calendar (year 100 to 9999).
Private Function DateDayNumber(ByVal CalendarYear As Long, ByVal CalendarMonth As Long, ByVal CalendarDay As Long) As Long
  Dim Shifted As Long
  Dim DayOfYear As Long

  'Years counted from March, so the leap day is the last day of the year (days from 0000-03-01).
  Shifted = CalendarYear
  If (CalendarMonth <= 2) Then Shifted = (Shifted - 1)
  If (CalendarMonth > 2) Then
    DayOfYear = ((((153 * (CalendarMonth - 3)) + 2) \ 5) + (CalendarDay - 1))
  Else
    DayOfYear = ((((153 * (CalendarMonth + 9)) + 2) \ 5) + (CalendarDay - 1))
  End If
  DateDayNumber = (((((Shifted * 365) + (Shifted \ 4)) - (Shifted \ 100)) + (Shifted \ 400)) + DayOfYear) - 693899
End Function

'Tells whether a day exists in a month of a year (1 to 9999) of the Gregorian calendar.
Private Function IsDateDay(ByVal CalendarYear As Long, ByVal CalendarMonth As Long, ByVal CalendarDay As Long) As Boolean
  Dim Last As Long

  If ((CalendarYear > 9999) Or (CalendarMonth < 1) Or (CalendarMonth > 12) Or (CalendarDay < 1)) Then Exit Function
  Last = DateMonthLength(CalendarYear, CalendarMonth)
  IsDateDay = (CalendarDay <= Last)
End Function

'Returns the number of days of a month (1 to 12) of a year of the Gregorian calendar.
Private Function DateMonthLength(ByVal CalendarYear As Long, ByVal CalendarMonth As Long) As Long
  Select Case CalendarMonth
    Case 4, 6, 9, 11
      DateMonthLength = 30
    Case 2
      If ((((CalendarYear Mod 4) = 0) And ((CalendarYear Mod 100) <> 0)) Or ((CalendarYear Mod 400) = 0)) Then DateMonthLength = 29 Else DateMonthLength = 28
    Case Else
      DateMonthLength = 31
  End Select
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
