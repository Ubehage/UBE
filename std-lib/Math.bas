Attribute VB_Name = "Math"
'VB6's functions on numbers (VBA.Math, and CDbl, CSng, CInt, CBool, CByte and CLngLng of VBA.Conversion), as UBE library code. The
'Public ones take whole numbers (LongLong); for a Single or Double the compiler calls the version for that type
'instead (AbsDouble, AbsSingle, AbsCurrency and the like), which keeps the fraction and gives that type, as VB6
'does. Round of a Single or Double is in Strings (StringRoundDouble), beside the decimal digits it works on; of a
'Currency here (RoundCurrency).
Option Explicit

'Rnd's seed (24 bits) Xor 327680, VB6's first seed, so that it starts as 0.
'One sequence for the whole program, as in VB6 (owner, 2026-12-18): every thread's Rnd takes the next number of
'it, and Randomize seeds it for all; RandomLock (LockEnter) lets one thread at a time read and change it.
Private RandomState As LongLong
Private RandomLock As Long

'Returns the next of VB6's random numbers, 0 or more and below 1 (VB6: Rnd, measured 2026-12-13: the same
'numbers in the same order): the seed becomes (seed * &H43FD43FD + &HC39EC3) And &HFFFFFF, and the number is
'seed / 2^24. Before that a negative Number sets the seed from its bits as a Single (Rnd(-1) always gives the
'same number); 0 gives the last number again. Null: error 94, text that is no number error 13.
Public Function Rnd(Optional ByVal Number As Single = 1) As Single
  Dim Seed As LongLong
  Dim Bits As LongLong

  If (Number < 0) Then Bits = (PeekLong(VarPtr(Number)) And 4294967295)
  LockEnter VarPtr(RandomLock)
  Seed = (RandomState Xor 327680)
  If (Number < 0) Then Seed = ((Bits + (Bits \ 16777216)) And 16777215)
  If (Number <> 0) Then Seed = (((Seed * 1140671485) + 12820163) And 16777215)
  RandomState = (Seed Xor 327680)
  LockLeave VarPtr(RandomLock)
  Rnd = (Seed / 16777216)
End Function

'Gives Rnd a new start from a number (VB6: Randomize, measured 2026-12-13): the high 32 bits of Number as a
'Double, their two halves Xor-ed, become bits 8 to 23 of the seed. Without a number the seconds of Timer are
'used. Null: error 94, text that is no number error 13.
Public Sub Randomize(Optional ByVal Number As Variant)
  Dim Value As Double
  Dim High As LongLong
  Dim Seed As LongLong

  On Error GoTo Failed
  If IsMissing(Number) Then Value = Timer() Else Value = Number
  High = (PeekLong(VarPtr(Value) + 4) And 4294967295)
  High = (((High \ 65536) Xor High) And 65535)
  LockEnter VarPtr(RandomLock)
  Seed = (RandomState Xor 327680)
  Seed = ((Seed And 255) Or (High * 256))
  RandomState = (Seed Xor 327680)
  LockLeave VarPtr(RandomLock)
  Exit Sub
Failed:
  Err.Raise Err.Number
End Sub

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

'Returns a value as a Boolean (VB6: CBool): True for any number but 0, text read as storing it does ("True",
'"False", a number; else error 13), Null error 94. The conversion is the parameter's store.
Public Function CBool(ByVal Value As Boolean) As Boolean
  CBool = Value
End Function

'Returns a value as a Byte (VB6: CByte): a fraction rounded half to even, True 255 (VB6), text read as a number;
'one outside 0 to 255 is error 6, Null error 94. The conversion is the parameter's store.
Public Function CByte(ByVal Value As Byte) As Byte
  CByte = Value
End Function

'Returns a value as a LongLong (64-bit VBA: CLngLng; VB6 has none): a fraction rounded half to even, text read
'as a number; one outside a LongLong is error 6, Null error 94. The conversion is the parameter's store.
Public Function CLngLng(ByVal Value As LongLong) As LongLong
  CLngLng = Value
End Function

'Returns a value as a Long128 (UBE's own): a fraction rounded half to even, text read as a number; one outside a
'Long128 is error 6, Null error 94. The conversion is the parameter's store.
Public Function CLng128(ByVal Value As Long128) As Long128
  CLng128 = Value
End Function

'Returns a Long128 without its sign (Abs of a Long128). The smallest has no positive counterpart: error 6.
Private Function AbsLong128(ByVal Number As Long128) As Long128
  If (Number >= 0) Then
    AbsLong128 = Number
  ElseIf (Number = (-170141183460469231731687303715884105727 - 1)) Then
    Err.Raise 6
  Else
    AbsLong128 = -Number
  End If
End Function

'Returns the sign of a Long128: -1, 0 or 1 (an Integer, as Sgn of any number).
Private Function SgnLong128(ByVal Number As Long128) As Integer
  If (Number > 0) Then
    SgnLong128 = 1
  ElseIf (Number < 0) Then
    SgnLong128 = -1
  End If
End Function

'Returns the whole part of a Long128: the number itself (Int of a Long128).
Private Function IntLong128(ByVal Number As Long128) As Long128
  IntLong128 = Number
End Function

'Returns the whole part of a Long128: the number itself (Fix of a Long128).
Private Function FixLong128(ByVal Number As Long128) As Long128
  FixLong128 = Number
End Function

'Returns a Long128 rounded to Decimals places: the number itself; Decimals below 0 or above 22 is error 5, as
'Round of any whole number.
Private Function RoundLong128(ByVal Number As Long128, Optional ByVal Decimals As Long = 0) As Long128
  If ((Decimals < 0) Or (Decimals > 22)) Then Err.Raise 5
  RoundLong128 = Number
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

'Returns a Date without its sign (Abs of a Date: a Date, VB6; -1.25 is 1.25, 1899-12-31 06:00:00). One past
'the last date is error 6, raised here so the caller's statement fails (a Date that is no date: a For counter
'past the last one).
Private Function AbsDate(ByVal Number As Date) As Date
  Dim Result As Double

  Result = AbsDouble(Number)
  If ((Result <= -657435) Or (Result >= 2958466)) Then Err.Raise 6
  AbsDate = Result
End Function

'Returns the sign of a Date: -1, 0 or 1 (Sgn of a Date, an Integer).
Private Function SgnDate(ByVal Number As Date) As Integer
  SgnDate = SgnDouble(Number)
End Function

'Returns a Date without its fraction, cut toward 0 (Fix of a Date: a Date, VB6; -1.25 is -1). Error 6 for one
'outside the dates, raised here (AbsDate).
Private Function FixDate(ByVal Number As Date) As Date
  Dim Result As Double

  Result = FixDouble(Number)
  If ((Result <= -657435) Or (Result >= 2958466)) Then Err.Raise 6
  FixDate = Result
End Function

'Returns the largest whole number not above a Date (Int of a Date: a Date, VB6; -1.25 is -2, which can be
'before the first date: error 6, raised here: AbsDate).
Private Function IntDate(ByVal Number As Date) As Date
  Dim Result As Double

  Result = IntDouble(Number)
  If ((Result <= -657435) Or (Result >= 2958466)) Then Err.Raise 6
  IntDate = Result
End Function

'Returns a number as a Currency (VB6: CCur): a Single or Double is its exact value rounded half to even to 4
'places, a String is read as a Currency, True is -1; one too large is error 6 before the call.
Public Function CCur(ByVal Number As Currency) As Currency
  CCur = Number
End Function

'Returns a Currency without its sign (Abs of a Currency): the smallest has no positive counterpart, error 6,
'raised so the caller's statement fails (as every error of these functions).
Private Function AbsCurrency(ByVal Number As Currency) As Currency
  If (MathUnits(Number) = (-9223372036854775807 - 1)) Then Err.Raise 6
  If (Number < 0) Then AbsCurrency = -Number Else AbsCurrency = Number
End Function

'Returns the sign of a Currency: -1, 0 or 1 (Sgn of a Currency, an Integer).
Private Function SgnCurrency(ByVal Number As Currency) As Integer
  If (Number > 0) Then
    SgnCurrency = 1
  ElseIf (Number < 0) Then
    SgnCurrency = -1
  End If
End Function

'Returns a Currency without its fraction, cut toward 0 (Fix of a Currency: Fix(-1.9999) is -1).
Private Function FixCurrency(ByVal Number As Currency) As Currency
  Dim Units As LongLong

  Units = MathUnits(Number)
  FixCurrency = MathFromUnits(Units - (Units Mod 10000))
End Function

'Returns the largest whole number not above a Currency (Int of a Currency: Int(-1.5) is -2); below the smallest
'Currency is error 6 (Int of -922337203685477.0001).
Private Function IntCurrency(ByVal Number As Currency) As Currency
  Dim Units As LongLong
  Dim Rest As LongLong

  Units = MathUnits(Number)
  Rest = (Units Mod 10000)
  If (Rest < 0) Then Rest = (Rest + 10000)
  If (Units < ((-9223372036854775807 - 1) + Rest)) Then Err.Raise 6
  IntCurrency = MathFromUnits(Units - Rest)
End Function

'Returns a Currency rounded to Decimals places after the point (Round of a Currency), halves to even on its exact
'value, as VB6 does (Round(2.345, 2) is 2.34, Round(2.355, 2) 2.36). From 4 places up it is the number itself
'(VB6: no upper limit, unlike a Double's 22); below 0 is error 5. Past the largest Currency is error 6.
Private Function RoundCurrency(ByVal Number As Currency, Optional ByVal Decimals As Long = 0) As Currency
  Dim Units As LongLong
  Dim Steps As LongLong
  Dim Rest As LongLong
  Dim Whole As LongLong
  Dim Change As LongLong

  If (Decimals < 0) Then Err.Raise 5
  If (Decimals >= 4) Then
    RoundCurrency = Number
    Exit Function
  End If
  Steps = 10
  Do While (Decimals < 3)
    Steps = (Steps * 10)
    Decimals = (Decimals + 1)
  Loop
  Units = MathUnits(Number)
  'Whole: Units cut toward 0 to whole steps; Rest: what is cut off; Change: the step away from 0 when Rest is
  'more than half a step, or half a step and Whole an odd number of steps.
  Rest = (Units Mod Steps)
  Whole = (Units - Rest)
  If (Rest > 0) Then Change = Steps Else Change = -Steps
  If ((Rest * 2) = Change) Then
    If (((Whole \ Steps) Mod 2) = 0) Then Change = 0
  ElseIf (((Rest * 2) < Steps) And ((Rest * 2) > -Steps)) Then
    Change = 0
  End If
  'Each side worked out so it fits 64 bits (whole numbers do not go beyond them on the way either).
  If (Change > 0) Then
    If (Whole > (9223372036854775807 - Change)) Then Err.Raise 6
  ElseIf (Change < 0) Then
    If (Whole < ((-9223372036854775807 - 1) - Change)) Then Err.Raise 6
  End If
  RoundCurrency = MathFromUnits(Whole + Change)
End Function

'Returns the 1/10000ths a Currency holds, as a whole number.
Private Function MathUnits(ByVal Number As Currency) As LongLong
  MathUnits = PeekLongLong(VarPtr(Number))
End Function

'Returns the Currency that holds these 1/10000ths.
Private Function MathFromUnits(ByVal Units As LongLong) As Currency
  Dim Number As Currency

  PokeLongLong VarPtr(Number), Units
  MathFromUnits = Number
End Function

'Returns the square root of a number (VB6: Sqr, a Double): below 0 is error 5 (Invalid procedure call). The
'exponent is halved, the mantissa's root found by Newton's method, and the result then rounded correctly by an
'exact check: the square of the root and of its neighbours' midpoints against the number (MathProduct).
Public Function Sqr(ByVal Number As Double) As Double
  Dim Bits As LongLong
  Dim Field As Long
  Dim Shift As Long
  Dim Scaled As Double
  Dim Root As Double
  Dim Pass As Long
  Dim High As Double
  Dim Low As Double
  Dim Rest As Double
  Dim Unit As Double

  If (Number < 0) Then Err.Raise 5
  If (Number = 0) Then
    Sqr = Number
    Exit Function
  End If
  Bits = MathBits(Number)
  Field = (Bits \ 4503599627370496)
  If (Field = 0) Then
    'Below the normal numbers: made normal first (times 2^54).
    Bits = MathBits(Number * 18014398509481984#)
    Field = (Bits \ 4503599627370496)
    Shift = -27
  End If
  'Scaled from 1 to below 4, an even power of two away from the number.
  If (((Field - 1023) Mod 2) = 0) Then
    Scaled = MathFromBits((Bits And 4503599627370495) + 4607182418800017408)
    Shift = (Shift + ((Field - 1023) \ 2))
  Else
    Scaled = MathFromBits((Bits And 4503599627370495) + 4611686018427387904)
    Shift = (Shift + ((Field - 1024) \ 2))
  End If
  Root = ((Scaled + 1) * 0.5)
  For Pass = 1 To 6
    Root = ((Root + (Scaled / Root)) * 0.5)
  Next Pass
  Unit = 2.2204460492503131E-16
  For Pass = 1 To 2
    Call MathProduct(Root, Root, High, Low)
    Rest = ((Scaled - High) - Low)
    If (Rest > (Root * Unit)) Then
      Root = (Root + Unit)
    ElseIf (Rest < -(Root * Unit)) Then
      Root = (Root - Unit)
    End If
  Next Pass
  Sqr = (Root * MathTwo(Shift))
End Function

'Returns e to the power of a number (VB6: Exp, a Double): above about 709.78 the result is too large, error 6
'(Overflow); below about -745.1 it is 0 (VB6).
Public Function Exp(ByVal Number As Double) As Double
  Dim Overflow As Boolean
  Dim Value As Double

  If Not (Number <= 709.78271289338397) Then Err.Raise 6
  If (Number < -745.2) Then Exit Function
  Value = MathExp(Number, 0, Overflow)
  If Overflow Then Err.Raise 6
  Exp = Value
End Function

'Returns the natural logarithm of a number (VB6: Log, a Double): 0 and below is error 5 (Invalid procedure call).
Public Function Log(ByVal Number As Double) As Double
  Dim High As Double
  Dim Low As Double

  If Not (Number > 0) Then Err.Raise 5
  Call MathLog(Number, High, Low)
  Log = (High + Low)
End Function

'Returns the sine of an angle in radians (VB6: Sin, a Double). From 2^63 up it is error 5, as in VB6 (whose
'processor gives up there). The library's errors are raised here, by the procedure the program calls: a raise
'goes up one level only.
Public Function Sin(ByVal Number As Double) As Double
  If Not ((Number < 9.2233720368547758E+18) And (Number > -9.2233720368547758E+18)) Then Err.Raise 5
  Sin = MathCircle(Number, 1)
End Function

'Returns the cosine of an angle in radians (VB6: Cos, a Double). From 2^63 up it is error 5 (VB6).
Public Function Cos(ByVal Number As Double) As Double
  If Not ((Number < 9.2233720368547758E+18) And (Number > -9.2233720368547758E+18)) Then Err.Raise 5
  Cos = MathCircle(Number, 2)
End Function

'Returns the tangent of an angle in radians (VB6: Tan, a Double). From 2^63 up it is error 5 (VB6).
Public Function Tan(ByVal Number As Double) As Double
  If Not ((Number < 9.2233720368547758E+18) And (Number > -9.2233720368547758E+18)) Then Err.Raise 5
  Tan = MathCircle(Number, 3)
End Function

'Returns the angle in radians whose tangent a number is, from -pi/2 to pi/2 (VB6: Atn, a Double). Near 0 a
'series; elsewhere the angle of a nearby point (1/2, 1, 3/2, or pi/2 less the angle of 1/x) and the series of
'what is left, worked out with extra digits (MathDivide).
Public Function Atn(ByVal Number As Double) As Double
  Dim Size As Double
  Dim BaseHigh As Double
  Dim BaseLow As Double
  Dim Top As Double
  Dim BottomHigh As Double
  Dim BottomLow As Double
  Dim High As Double
  Dim Low As Double
  Dim Square As Double
  Dim Series As Double
  Dim Sum As Double
  Dim Rest As Double

  If (Number < 0) Then Size = -Number Else Size = Number
  If (Size < 0.4375) Then
    High = Size
  ElseIf (Size > 1.152921504606847E+18) Then
    BaseHigh = 1.5707963267948966
    BaseLow = 6.123233995736766E-17
  Else
    If (Size < 0.6875) Then
      'Around 1/2: atn(x) = atn(1/2) + atn((2x - 1) / (2 + x)).
      BaseHigh = 0.46364760900080609
      BaseLow = 2.2698777452961687E-17
      Top = ((Size + Size) - 1)
      Call MathSum(2, Size, BottomHigh, BottomLow)
    ElseIf (Size < 1.1875) Then
      'Around 1: atn(x) = pi/4 + atn((x - 1) / (x + 1)).
      BaseHigh = 0.78539816339744828
      BaseLow = 3.061616997868383E-17
      Top = (Size - 1)
      Call MathSum(Size, 1, BottomHigh, BottomLow)
    ElseIf (Size < 2.4375) Then
      'Around 3/2: atn(x) = atn(3/2) + atn((2x - 3) / (2 + 3x)).
      BaseHigh = 0.98279372324732905
      BaseLow = 1.3903311031230998E-17
      Top = ((Size + Size) - 3)
      Call MathProduct(3, Size, BottomHigh, BottomLow)
      Call MathAddDouble(BottomHigh, BottomLow, 2, 0, BottomHigh, BottomLow)
    Else
      'Large: atn(x) = pi/2 - atn(1/x).
      BaseHigh = 1.5707963267948966
      BaseLow = 6.123233995736766E-17
      Top = -1
      BottomHigh = Size
    End If
    Call MathDivide(Top, 0, BottomHigh, BottomLow, High, Low)
  End If
  If (Size <= 1.152921504606847E+18) Then
    Square = (High * High)
    Series = MathAtnSeries(Square)
    Call MathSum(BaseHigh, High, Sum, Rest)
    Sum = (Sum + ((((Rest + BaseLow) + (High * (Square * Series))) + (Low * (1 - Square)))))
  Else
    Sum = BaseHigh
  End If
  If (Number < 0) Then Atn = -Sum Else Atn = Sum
End Function

'Returns a number to a power (VB6: X ^ Y, a Double): Y = 0 gives 1, also for X = 0 (VB6); 0 to a negative
'power is error 5, a negative number to a power that is not whole too; a result too large is error 6. Worked
'out as e^(Y * log X) with twice the digits (MathLog, MathExp), so whole results (2 ^ 10) come out exact.
Private Function Power(ByVal Base As Double, ByVal Exponent As Double) As Double
  Dim Size As Double
  Dim Negative As Boolean
  Dim Half As Double
  Dim LogHigh As Double
  Dim LogLow As Double
  Dim High As Double
  Dim Low As Double
  Dim Total As Double
  Dim Overflow As Boolean

  If (Exponent = 0) Then
    Power = 1
    Exit Function
  End If
  If (Base = 0) Then
    If (Exponent < 0) Then Err.Raise 5
    Exit Function
  End If
  Size = Base
  If (Base < 0) Then
    If (FixDouble(Exponent) <> Exponent) Then Err.Raise 5
    Size = -Base
    'Odd whole powers keep the sign; from 2^53 up every Double is even.
    If ((Exponent < 9007199254740992#) And (Exponent > -9007199254740992#)) Then
      Half = (Exponent * 0.5)
      Negative = (FixDouble(Half) <> Half)
    End If
  End If
  If (Size = 1) Then
    If Negative Then Power = -1 Else Power = 1
    Exit Function
  End If
  If Not ((Exponent < 1E+19) And (Exponent > -1E+19)) Then
    'Then |Y * log X| is above 1100 (log X is at least 2^-53 away from 0): too large, or 0.
    If ((Size > 1) = (Exponent > 0)) Then Err.Raise 6
    Exit Function
  End If
  Call MathLog(Size, LogHigh, LogLow)
  Call MathProduct(Exponent, LogHigh, High, Low)
  Low = (Low + (Exponent * LogLow))
  Total = (High + Low)
  Low = ((High - Total) + Low)
  High = Total
  If Not (High <= 709.78271289338397) Then Err.Raise 6
  If (High < -745.2) Then Exit Function
  Total = MathExp(High, Low, Overflow)
  If Overflow Then Err.Raise 6
  If Negative Then Power = -Total Else Power = Total
End Function

'Returns e^(High + Low) (High from -745.2 to 709.78, Low much smaller): High is split into k*ln(2) and a rest
'of at most ln(2)/2 (ln(2) in two parts, so k*ln(2)'s high part is exact), e^rest by its series, then
'times 2^k (MathTwo, rounded once also below the normal numbers). At the very top (2^1024 or more) it sets
'Overflow and returns 0 instead, so the caller raises error 6 (a helper's raise would not reach the program).
Private Function MathExp(ByVal High As Double, ByVal Low As Double, ByRef Overflow As Boolean) As Double
  Dim Whole As Long
  Dim Rest As Double
  Dim RestLow As Double
  Dim Part As Double
  Dim Square As Double
  Dim SquareLow As Double
  Dim Series As Double
  Dim Sum As Double
  Dim SumLow As Double
  Dim Total As Double
  Dim TotalLow As Double
  Dim Value As Double

  Whole = (High * 1.4426950408889634)
  Part = (High - (Whole * 0.69314718055920821))
  Rest = (Part - (Whole * 7.3710025651677989E-13))
  RestLow = (((Part - Rest) - (Whole * 7.3710025651677989E-13)) + Low)
  'e^r = 1 + r + r^2/2 (with twice the digits) + r^3 * (1/3! + r/4! + ... + r^10/13!).
  Call MathProduct(Rest, Rest, Square, SquareLow)
  Series = (0.00019841269841269841 + (Rest * (2.4801587301587302E-05 + (Rest * (2.7557319223985893E-06 + (Rest * (2.7557319223985888E-07 + _
    (Rest * (2.505210838544172E-08 + (Rest * (2.08767569878681E-09 + (Rest * 1.6059043836821613E-10))))))))))))
  Series = ((Square * Rest) * (0.16666666666666666 + (Rest * (0.041666666666666664 + (Rest * (0.0083333333333333332 + _
    (Rest * (0.0013888888888888889 + (Rest * Series)))))))))
  Call MathSum(1, Rest, Sum, SumLow)
  Call MathSum(Sum, (Square * 0.5), Total, TotalLow)
  'RestLow (with the caller's Low, up to half the last bit of High) adds RestLow * e^r, not RestLow * (1 + r).
  Series = (Series + (SquareLow * 0.5))
  Value = (Total + ((TotalLow + SumLow) + (Series + (RestLow * (((1 + Rest) + (Square * 0.5)) + Series)))))
  If (Whole > 1023) Then
    If Not (Value < 1) Then
      Overflow = True
      Exit Function
    End If
    MathExp = ((Value * 2) * MathTwo(Whole - 1))
  ElseIf (Whole < -1022) Then
    MathExp = ((Value * MathTwo(Whole + 54)) * 5.5511151231257827E-17)
  Else
    MathExp = (Value * MathTwo(Whole))
  End If
End Function

'Works out the natural logarithm of a number above 0 with twice the digits: High + Low. The number is m * 2^e
'with m from 1/sqrt(2) to sqrt(2); log(m) = log(1 + f) = 2 atanh(s) with s = f / (2 + f), whose first terms
'are worked out with extra digits (MathDivide, MathProduct); e * ln(2) in two parts.
Private Sub MathLog(ByVal Number As Double, ByRef High As Double, ByRef Low As Double)
  Dim Bits As LongLong
  Dim Field As Long
  Dim Exponent As Long
  Dim Scaled As Double
  Dim Part As Double
  Dim BottomHigh As Double
  Dim BottomLow As Double
  Dim SHigh As Double
  Dim SLow As Double
  Dim SquareHigh As Double
  Dim SquareLow As Double
  Dim CubeHigh As Double
  Dim CubeLow As Double
  Dim Square As Double
  Dim Series As Double
  Dim TermHigh As Double
  Dim TermLow As Double
  Dim SumHigh As Double
  Dim SumLow As Double

  Bits = MathBits(Number)
  Field = (Bits \ 4503599627370496)
  If (Field = 0) Then
    Bits = MathBits(Number * 18014398509481984#)
    Field = (Bits \ 4503599627370496)
    Exponent = -54
  End If
  Exponent = (Exponent + (Field - 1023))
  Scaled = MathFromBits((Bits And 4503599627370495) + 4607182418800017408)
  If (Scaled > 1.4142135623730951) Then
    Scaled = (Scaled * 0.5)
    Exponent = (Exponent + 1)
  End If
  Part = (Scaled - 1)
  'log(1 + f) = 2s + 2s^3/3 + 2s^5/5 + ...: 2s and 2s^3/3 with twice the digits, the rest as Doubles.
  Call MathSum(2, Part, BottomHigh, BottomLow)
  Call MathDivide(Part, 0, BottomHigh, BottomLow, SHigh, SLow)
  Call MathMultiply(SHigh, SLow, SHigh, SLow, SquareHigh, SquareLow)
  Call MathMultiply(SquareHigh, SquareLow, SHigh, SLow, CubeHigh, CubeLow)
  Call MathMultiply(CubeHigh, CubeLow, 0.66666666666666663, 3.7007434154171886E-17, TermHigh, TermLow)
  Square = SquareHigh
  Series = (0.40000000000000002 + (Square * (0.2857142857142857 + (Square * (0.22222222222222221 + (Square * (0.18181818181818182 + _
    (Square * (0.15384615384615385 + (Square * (0.13333333333333333 + (Square * (0.11764705882352941 + (Square * (0.10526315789473684 + _
    (Square * (0.095238095238095233 + (Square * (0.086956521739130432 + (Square * (0.080000000000000002 + (Square * 0.07407407407407407))))))))))))))))))))))
  Call MathAddDouble(SHigh + SHigh, SLow + SLow, TermHigh, TermLow, SumHigh, SumLow)
  Call MathAddDouble(SumHigh, SumLow, (CubeHigh * Square) * Series, 0, SumHigh, SumLow)
  Call MathAddDouble(Exponent * 0.69314718055920821, Exponent * 7.3710025651677989E-13, SumHigh, SumLow, High, Low)
End Sub

'Works out Sin (Which 1), Cos (2) or Tan (3) of a number below 2^63 (checked by the caller). The angle is brought to
'-pi/4 to pi/4 and a quarter turn count (MathReduce), and the sine or cosine of what is left worked out with
'twice the digits (MathSine, MathCosine).
Private Function MathCircle(ByVal Number As Double, ByVal Which As Long) As Double
  Dim Size As Double
  Dim Quarter As Long
  Dim High As Double
  Dim Low As Double
  Dim SineHigh As Double
  Dim SineLow As Double
  Dim CosineHigh As Double
  Dim CosineLow As Double
  Dim Value As Double
  Dim Turn As Double

  If (Number < 0) Then Size = -Number Else Size = Number
  If (Size <= 0.78539816339744828) Then
    High = Size
  Else
    Call MathReduce(Size, Quarter, High, Low)
  End If
  If (Which = 2) Then
    Quarter = ((Quarter + 1) Mod 4)
  End If
  'Only what is used: Sin and Cos need the sine in even quarters, the cosine in odd ones; Tan both.
  If ((Which = 3) Or ((Quarter Mod 2) = 0)) Then Call MathSine(High, Low, SineHigh, SineLow)
  If ((Which = 3) Or ((Quarter Mod 2) = 1)) Then Call MathCosine(High, Low, CosineHigh, CosineLow)
  If (Which = 3) Then
    If ((Quarter Mod 2) = 0) Then
      Call MathDivide(SineHigh, SineLow, CosineHigh, CosineLow, Value, Turn)
    Else
      Call MathDivide(CosineHigh, CosineLow, SineHigh, SineLow, Value, Turn)
      Value = -Value
    End If
    If (Number < 0) Then Value = -Value
  Else
    Select Case Quarter
      Case 0
        Value = SineHigh
      Case 1
        Value = CosineHigh
      Case 2
        Value = -SineHigh
      Case Else
        Value = -CosineHigh
    End Select
    'The sine is odd: Sin(-x) = -Sin(x); the cosine is even (counted from the sine a quarter turn on).
    If ((Number < 0) And (Which = 1)) Then Value = -Value
  End If
  MathCircle = Value
End Function

'Brings an angle (Size, from pi/4 to below 2^63) to High + Low from -pi/4 to pi/4 and Quarter, the number of
'quarter turns taken away (0 to 3): Size times 2/pi is worked out exactly with 288 bits of 2/pi in limbs of 24
'bits (MathTwoOverPi), so even an angle very near a multiple of pi/2 keeps all its digits.
Private Sub MathReduce(ByVal Size As Double, ByRef Quarter As Long, ByRef High As Double, ByRef Low As Double)
  Dim Bits As LongLong
  Dim Mantissa As LongLong
  Dim Exponent As Long
  Dim MantissaHigh As LongLong
  Dim MantissaLow As LongLong
  Dim Limbs(0 To 15) As LongLong
  Dim Index As Long
  Dim Constant As LongLong
  Dim Carry As LongLong
  Dim Point As Long
  Dim Up As Boolean
  Dim Piece As LongLong
  Dim Span As Long
  Dim Value As Double
  Dim Sum As Double
  Dim Rest As Double
  Dim FractionHigh As Double
  Dim FractionLow As Double

  Bits = MathBits(Size)
  Mantissa = ((Bits And 4503599627370495) + 4503599627370496)
  Exponent = ((Bits \ 4503599627370496) - 1075)
  MantissaHigh = (Mantissa \ 16777216)
  MantissaLow = (Mantissa And 16777215)
  For Index = 1 To 12
    Constant = MathTwoOverPi(Index)
    Limbs(12 - Index) = (Limbs(12 - Index) + (MantissaLow * Constant))
    Limbs(13 - Index) = (Limbs(13 - Index) + (MantissaHigh * Constant))
  Next Index
  For Index = 0 To 14
    Carry = (Limbs(Index) \ 16777216)
    Limbs(Index) = (Limbs(Index) And 16777215)
    Limbs(Index + 1) = (Limbs(Index + 1) + Carry)
  Next Index
  'The bits from Point up are the whole quarter turns; the two lowest count, the one below rounds.
  Point = (288 - Exponent)
  Quarter = CLng((Limbs(Point \ 24) \ MathPowerWhole(Point Mod 24)) And 1)
  Quarter = (Quarter + (2 * CLng((Limbs((Point + 1) \ 24) \ MathPowerWhole((Point + 1) Mod 24)) And 1)))
  Up = (((Limbs((Point - 1) \ 24) \ MathPowerWhole((Point - 1) Mod 24)) And 1) = 1)
  'The fraction below Point (from 1, less the fraction, when rounded up), with twice the digits.
  For Index = ((Point - 1) \ 24) To 0 Step -1
    If (Index = ((Point - 1) \ 24)) Then Span = (Point - (24 * Index)) Else Span = 24
    Piece = (Limbs(Index) And (MathPowerWhole(Span) - 1))
    If Up Then Piece = ((MathPowerWhole(Span) - 1) - Piece)
    Value = (Piece * MathTwo((24 * Index) - Point))
    Call MathSum(FractionHigh, Value, Sum, Rest)
    FractionHigh = Sum
    FractionLow = (FractionLow + Rest)
  Next Index
  Sum = (FractionHigh + FractionLow)
  FractionLow = ((FractionHigh - Sum) + FractionLow)
  FractionHigh = Sum
  Call MathMultiply(FractionHigh, FractionLow, 1.5707963267948966, 6.123233995736766E-17, High, Low)
  If Up Then
    Quarter = ((Quarter + 1) Mod 4)
    High = -High
    Low = -Low
  End If
End Sub

'Works out the sine of High + Low (from -pi/4 to pi/4, Low much smaller) as High + Low: the series of sin to
'x^19, and the cosine's first terms for Low.
Private Sub MathSine(ByVal High As Double, ByVal Low As Double, ByRef SineHigh As Double, ByRef SineLow As Double)
  Dim Square As Double
  Dim Series As Double
  Dim Tail As Double

  Square = (High * High)
  Series = (-0.16666666666666666 + (Square * (0.0083333333333333332 + (Square * (-0.00019841269841269841 + (Square * (2.7557319223985893E-06 + _
    (Square * (-2.505210838544172E-08 + (Square * (1.6059043836821613E-10 + (Square * (-7.6471637318198164E-13 + _
    (Square * (2.8114572543455206E-15 + (Square * -8.2206352466243295E-18))))))))))))))))
  Tail = ((High * (Square * Series)) + (Low * (1 - (Square * 0.5))))
  SineHigh = (High + Tail)
  SineLow = ((High - SineHigh) + Tail)
End Sub

'Works out the cosine of High + Low (from -pi/4 to pi/4, Low much smaller) as High + Low: 1 - x^2/2 with x^2
'exact (MathProduct), the series of cos to x^20, and the sine's first term for Low.
Private Sub MathCosine(ByVal High As Double, ByVal Low As Double, ByRef CosineHigh As Double, ByRef CosineLow As Double)
  Dim SquareHigh As Double
  Dim SquareLow As Double
  Dim Half As Double
  Dim Whole As Double
  Dim Rest As Double
  Dim Series As Double
  Dim Tail As Double

  Call MathProduct(High, High, SquareHigh, SquareLow)
  Half = (SquareHigh * 0.5)
  Whole = (1 - Half)
  Rest = ((1 - Whole) - Half)
  Series = (0.041666666666666664 + (SquareHigh * (-0.0013888888888888889 + (SquareHigh * (2.4801587301587302E-05 + (SquareHigh * (-2.7557319223985888E-07 + _
    (SquareHigh * (2.08767569878681E-09 + (SquareHigh * (-1.1470745597729725E-11 + (SquareHigh * (4.7794773323873853E-14 + _
    (SquareHigh * (-1.5619206968586225E-16 + (SquareHigh * 4.1103176233121648E-19))))))))))))))))
  Tail = (Rest + ((((SquareHigh * SquareHigh) * Series) - (SquareLow * 0.5)) - (High * Low)))
  CosineHigh = (Whole + Tail)
  CosineLow = ((Whole - CosineHigh) + Tail)
End Sub

'Returns the series of atn(x) / x - 1 divided by x^2 for Square = x^2 (|x| below 0.44): -1/3 + x^2/5 - ...,
'to x^48.
Private Function MathAtnSeries(ByVal Square As Double) As Double
  Dim Series As Double

  Series = (-0.043478260869565216 + (Square * (0.040000000000000001 + (Square * (-0.037037037037037035 + (Square * (0.034482758620689655 + _
    (Square * (-0.032258064516129031 + (Square * (0.030303030303030304 + (Square * (-0.028571428571428571 + (Square * (0.027027027027027029 + _
    (Square * (-0.02564102564102564 + (Square * (0.024390243902439025 + (Square * (-0.023255813953488372 + (Square * (0.022222222222222223 + _
    (Square * (-0.021276595744680851 + (Square * 0.020408163265306121))))))))))))))))))))))))))
  MathAtnSeries = (-0.33333333333333331 + (Square * (0.20000000000000001 + (Square * (-0.14285714285714285 + (Square * (0.1111111111111111 + _
    (Square * (-0.090909090909090912 + (Square * (0.076923076923076927 + (Square * (-0.066666666666666666 + (Square * (0.058823529411764705 + _
    (Square * (-0.052631578947368418 + (Square * (0.047619047619047616 + (Square * Series))))))))))))))))))))
End Function

'Returns 24 bits of 2/pi: limb Index (1 is the first 24 bits after the point; 12 limbs, 288 bits).
Private Function MathTwoOverPi(ByVal Index As Long) As LongLong
  Select Case Index
    Case 1
      MathTwoOverPi = 10680707
    Case 2
      MathTwoOverPi = 7228996
    Case 3
      MathTwoOverPi = 1387004
    Case 4
      MathTwoOverPi = 2578385
    Case 5
      MathTwoOverPi = 16069853
    Case 6
      MathTwoOverPi = 12639074
    Case 7
      MathTwoOverPi = 9804092
    Case 8
      MathTwoOverPi = 4427841
    Case 9
      MathTwoOverPi = 16666979
    Case 10
      MathTwoOverPi = 11263675
    Case 11
      MathTwoOverPi = 12935607
    Case Else
      MathTwoOverPi = 2387514
  End Select
End Function

'Returns 2^Exponent as a whole number (Exponent 0 to 24): MathTwo's Double, which holds it exactly.
Private Function MathPowerWhole(ByVal Exponent As Long) As LongLong
  MathPowerWhole = MathTwo(Exponent)
End Function

'Returns 2^Exponent as a Double (Exponent from -1022 to 1023), made from its bits.
Private Function MathTwo(ByVal Exponent As Long) As Double
  MathTwo = MathFromBits((Exponent + 1023) * 4503599627370496)
End Function

'Returns the 64 bits of a Double.
Private Function MathBits(ByVal Number As Double) As LongLong
  MathBits = PeekLongLong(VarPtr(Number))
End Function

'Returns the Double whose 64 bits these are.
Private Function MathFromBits(ByVal Bits As LongLong) As Double
  Dim Number As Double

  PokeLongLong VarPtr(Number), Bits
  MathFromBits = Number
End Function

'Works out A + B exactly as High + Low (High the rounded sum, Low what rounding left out).
Private Sub MathSum(ByVal A As Double, ByVal B As Double, ByRef High As Double, ByRef Low As Double)
  Dim Back As Double

  High = (A + B)
  Back = (High - A)
  Low = ((A - (High - Back)) + (B - Back))
End Sub

'Works out A * B exactly as High + Low (Dekker: each split into two halves of 26 bits, whose products are
'exact). A and B stay far below 2^996.
Private Sub MathProduct(ByVal A As Double, ByVal B As Double, ByRef High As Double, ByRef Low As Double)
  Dim Big As Double
  Dim AHigh As Double
  Dim ALow As Double
  Dim BHigh As Double
  Dim BLow As Double

  Big = (134217729# * A)
  AHigh = (Big - (Big - A))
  ALow = (A - AHigh)
  Big = (134217729# * B)
  BHigh = (Big - (Big - B))
  BLow = (B - BHigh)
  High = (A * B)
  Low = ((((AHigh * BHigh) - High) + (AHigh * BLow)) + (ALow * BHigh)) + (ALow * BLow)
End Sub

'Adds two numbers of twice the digits (AHigh + ALow, BHigh + BLow) into High + Low.
Private Sub MathAddDouble(ByVal AHigh As Double, ByVal ALow As Double, ByVal BHigh As Double, ByVal BLow As Double, ByRef High As Double, ByRef Low As Double)
  Dim Sum As Double
  Dim Rest As Double

  Call MathSum(AHigh, BHigh, Sum, Rest)
  Rest = (Rest + (ALow + BLow))
  High = (Sum + Rest)
  Low = ((Sum - High) + Rest)
End Sub

'Multiplies two numbers of twice the digits (AHigh + ALow, BHigh + BLow) into High + Low.
Private Sub MathMultiply(ByVal AHigh As Double, ByVal ALow As Double, ByVal BHigh As Double, ByVal BLow As Double, ByRef High As Double, ByRef Low As Double)
  Dim Product As Double
  Dim Rest As Double

  Call MathProduct(AHigh, BHigh, Product, Rest)
  Rest = (Rest + ((AHigh * BLow) + (ALow * BHigh)))
  High = (Product + Rest)
  Low = ((Product - High) + Rest)
End Sub

'Divides two numbers of twice the digits (AHigh + ALow by BHigh + BLow, not 0) into High + Low: the quotient,
'and the remainder (exact through MathProduct) divided once more.
Private Sub MathDivide(ByVal AHigh As Double, ByVal ALow As Double, ByVal BHigh As Double, ByVal BLow As Double, ByRef High As Double, ByRef Low As Double)
  Dim Quotient As Double
  Dim Product As Double
  Dim Rest As Double
  Dim Remainder As Double

  Quotient = (AHigh / BHigh)
  Call MathProduct(Quotient, BHigh, Product, Rest)
  Remainder = ((((AHigh - Product) - Rest) + ALow) - (Quotient * BLow))
  Rest = (Remainder / BHigh)
  High = (Quotient + Rest)
  Low = ((Quotient - High) + Rest)
End Sub
