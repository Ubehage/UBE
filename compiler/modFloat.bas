Attribute VB_Name = "modFloat"
'Floating-point numbers written in a program (1.5, 1E-3, 2#, 0.1!): reads their text and works out the exact
'IEEE bits of the nearest Double or Single, rounded half to even, with whole numbers only (big numbers in
'16-bit limbs), so the compiler needs no floating-point arithmetic of its own.
Option Explicit

'A whole number of any size: Limbs(0) holds its lowest 16 bits; Count limbs are used (0 for zero).
Private Type BigNumber
  Limbs() As Long
  Count As Long
End Type

Private Const LIMB As Long = 65536
'Significant digits kept of a number written in a program (ReadFloatText).
Private Const MOST_DIGITS As Long = 800

'Tells whether the text of a floating-point number token makes a Single (it ends in !).
Public Function IsSingleText(ByVal Text As String) As Boolean
  IsSingleText = (Right$(Text, 1) = "!")
End Function

'Tells whether the text of a number token makes a Currency (it ends in @).
Public Function IsCurrencyText(ByVal Text As String) As Boolean
  IsCurrencyText = (Right$(Text, 1) = "@")
End Function

'Works out the value of a Currency number token's text (digits, an optional point and digits, an optional
'exponent E or D with a sign, then @) in 1/10000ths, as decimal digits: the digits are rounded half to even at
'the fourth place after the point (VB6, measured 2026-12-11: 1.00005@ is 1, 0.00015@ is 0.0002). Returns "" and
'sets Raw, or a message when the number is too large for a Currency (VB6: Syntax error).
Public Function CurrencyValue(ByVal Text As String, ByRef Raw As String) As String
  Dim Digits As String
  Dim Exponent As Long
  Dim Kept As Long
  Dim Dropped As String
  Dim Up As Boolean
  Dim Position As Long

  CurrencyValue = "The number " & Text & " is too large for a Currency (922337203685477.5807 at most)."
  If Not ReadFloatText(Text, Digits, Exponent) Then Exit Function
  'In 1/10000ths: the digits times 10 ^ (Exponent + 4).
  Exponent = (Exponent + 4)
  If (Len(Digits) = 0) Then
    Raw = "0"
  ElseIf (Exponent >= 0) Then
    If ((Len(Digits) + Exponent) > 19) Then Exit Function
    Raw = Digits & String$(Exponent, "0")
  Else
    Kept = (Len(Digits) + Exponent)
    If (Kept <= 0) Then
      Raw = "0"
    Else
      Raw = Left$(Digits, Kept)
    End If
    If (Kept >= 0) Then
      'Up when the digits dropped are more than half, or just half and the last digit kept is odd.
      Dropped = Mid$(Digits, (Kept + 1))
      If (Left$(Dropped, 1) > "5") Then
        Up = True
      ElseIf (Left$(Dropped, 1) = "5") Then
        For Position = 2 To Len(Dropped)
          If (Mid$(Dropped, Position, 1) <> "0") Then Up = True
        Next Position
        If ((InStr("13579", Right$(Raw, 1)) > 0)) Then Up = True
      End If
      If Up Then Raw = DigitsPlusOne(Raw)
    End If
  End If
  If Not DecimalAtMost(Raw, "9223372036854775807") Then Exit Function
  CurrencyValue = ""
End Function

'Rounds a number's text (digits, an optional point and digits, an optional exponent E with a sign; no sign of its
'own) times 10^Places half to even to a whole number, as a program reads text into a whole number (Places 0) or
'a Currency (Places 4; Strings.StringReadScaled), and sets Raw to its decimal digits. Returns False when it has more
'than 40 digits (far beyond 128 bits).
Public Function DecimalTextScaled(ByVal Text As String, ByVal Places As Long, ByRef Raw As String) As Boolean
  Dim Digits As String
  Dim Exponent As Long
  Dim Kept As Long
  Dim Dropped As String
  Dim Up As Boolean
  Dim Position As Long

  If Not ReadFloatText(Text, Digits, Exponent) Then Exit Function
  Exponent = (Exponent + Places)
  If (Len(Digits) = 0) Then
    Raw = "0"
  ElseIf (Exponent >= 0) Then
    If ((Len(Digits) + Exponent) > 40) Then Exit Function
    Raw = Digits & String$(Exponent, "0")
  Else
    Kept = (Len(Digits) + Exponent)
    If (Kept <= 0) Then
      Raw = "0"
    Else
      Raw = Left$(Digits, Kept)
    End If
    If (Kept >= 0) Then
      'Up when the digits dropped are more than half, or just half and the last digit kept is odd.
      Dropped = Mid$(Digits, (Kept + 1))
      If (Left$(Dropped, 1) > "5") Then
        Up = True
      ElseIf (Left$(Dropped, 1) = "5") Then
        For Position = 2 To Len(Dropped)
          If (Mid$(Dropped, Position, 1) <> "0") Then Up = True
        Next Position
        If ((InStr("13579", Right$(Raw, 1)) > 0)) Then Up = True
      End If
      If Up Then Raw = DigitsPlusOne(Raw)
    End If
  End If
  DecimalTextScaled = True
End Function

'Returns decimal digits (no sign) plus 1.
Private Function DigitsPlusOne(ByVal Digits As String) As String
  Dim Position As Long
  Dim Digit As Long

  Position = Len(Digits)
  Do While (Position > 0)
    Digit = (AscW(Mid$(Digits, Position, 1)) - 48)
    If (Digit < 9) Then
      DigitsPlusOne = Left$(Digits, (Position - 1)) & ChrW$(49 + Digit) & String$((Len(Digits) - Position), "0")
      Exit Function
    End If
    Position = (Position - 1)
  Loop
  DigitsPlusOne = "1" & String$(Len(Digits), "0")
End Function

'Works out the bits of a floating-point number token's text (digits, an optional point and digits, an optional
'exponent E or D with a sign, an optional ! or #) as LLVM writes a Double constant: 0x and 16 hex digits (a
'Single's value is written as the Double it is exactly). Returns "" and sets Bits, or a message when the
'number is too large for its type.
Public Function FloatBits(ByVal Text As String, ByRef Bits As String) As String
  Dim Digits As String
  Dim Exponent As Long
  Dim IsSingle As Boolean
  Dim Mantissa As BigNumber
  Dim Power As Long
  Dim Precision As Long
  Dim Lowest As Long
  Dim Highest As Long

  IsSingle = IsSingleText(Text)
  If Not ReadFloatText(Text, Digits, Exponent) Then
    If IsSingle Then
      FloatBits = "The number " & Text & " is too large for a Single (about 3.4E+38 at most)."
    Else
      FloatBits = "The number " & Text & " is too large for a Double (about 1.8E+308 at most)."
    End If
    Exit Function
  End If
  If IsSingle Then
    Precision = 24
    Lowest = -149
    Highest = 127
  Else
    Precision = 53
    Lowest = -1074
    Highest = 1023
  End If
  If (Len(Digits) = 0) Then
    Bits = "0x0000000000000000"
    Exit Function
  End If
  If Not NearestBinary(Digits, Exponent, Precision, Lowest, Mantissa, Power) Then
    Bits = "0x0000000000000000"
    Exit Function
  End If
  If ((BitLength(Mantissa) + Power - 1) > Highest) Then
    If IsSingle Then
      FloatBits = "The number " & Text & " is too large for a Single (about 3.4E+38 at most)."
    Else
      FloatBits = "The number " & Text & " is too large for a Double (about 1.8E+308 at most)."
    End If
    Exit Function
  End If
  Bits = DoubleHex(Mantissa, Power)
End Function

'Splits a floating-point number's text into its significant digits (no leading zeros; "" for zero) and the
'power of ten they are multiplied by. Returns False when the number is far too large for any type. Beyond
'MOST_DIGITS significant digits the rest only says whether it is more than the digits kept: a 1 after them
'stands for any that are not 0 (768 digits always decide how a Double rounds), so a number of a million
'digits takes no longer than one of 800.
Private Function ReadFloatText(ByVal Text As String, ByRef Digits As String, ByRef Exponent As Long) As Boolean
  Dim Position As Long
  Dim Char As String
  Dim InFraction As Boolean
  Dim ExponentText As String
  Dim Negative As Boolean
  Dim Dropped As Boolean

  Position = 1
  Do While (Position <= Len(Text))
    Char = Mid$(Text, Position, 1)
    If ((Char >= "0") And (Char <= "9")) Then
      If (Len(Digits) >= MOST_DIGITS) Then
        'Dropped: a whole-number digit still makes the number 10 times larger.
        If (Char <> "0") Then Dropped = True
        If Not InFraction Then Exponent = (Exponent + 1)
      Else
        If ((Len(Digits) > 0) Or (Char <> "0")) Then Digits = Digits & Char
        If InFraction Then Exponent = (Exponent - 1)
      End If
    ElseIf (Char = ".") Then
      InFraction = True
    Else
      Exit Do
    End If
    Position = (Position + 1)
  Loop
  If (Position <= Len(Text)) Then
    Char = Mid$(Text, Position, 1)
    If ((Char = "e") Or (Char = "E") Or (Char = "d") Or (Char = "D")) Then
      Position = (Position + 1)
      Char = Mid$(Text, Position, 1)
      If (Char = "-") Then
        Negative = True
        Position = (Position + 1)
      ElseIf (Char = "+") Then
        Position = (Position + 1)
      End If
      Do While (Position <= Len(Text))
        Char = Mid$(Text, Position, 1)
        If ((Char < "0") Or (Char > "9")) Then Exit Do
        If ((Len(ExponentText) > 0) Or (Char <> "0")) Then ExponentText = ExponentText & Char
        Position = (Position + 1)
      Loop
    End If
  End If
  ReadFloatText = True
  If (Len(Digits) = 0) Then Exit Function
  If Dropped Then
    Digits = Digits & "1"
    Exponent = (Exponent - 1)
  End If
  If (Len(ExponentText) > 6) Then
    'Far beyond any type: zero when negative, too large otherwise.
    If Negative Then Digits = "" Else ReadFloatText = False
    Exit Function
  End If
  If Negative Then Exponent = (Exponent - CLng("0" & ExponentText)) Else Exponent = (Exponent + CLng("0" & ExponentText))
  'Its size in powers of ten: beyond 1E+310 too large, below 1E-400 zero.
  If ((Len(Digits) + Exponent) > 310) Then
    ReadFloatText = False
  ElseIf ((Len(Digits) + Exponent) < -400) Then
    Digits = ""
  End If
End Function

'Works out the nearest number Mantissa * 2^Power to Digits * 10^Exponent with at most Precision bits, rounded half
'to even; Power is never below Lowest (smaller numbers lose bits, as IEEE's subnormal numbers do). Returns
'False when the number rounds to zero.
Private Function NearestBinary(ByVal Digits As String, ByVal Exponent As Long, ByVal Precision As Long, ByVal Lowest As Long, Mantissa As BigNumber, ByRef Power As Long) As Boolean
  Dim Top As BigNumber
  Dim Bottom As BigNumber
  Dim Scaled As BigNumber
  Dim Divisor As BigNumber
  Dim Rest As BigNumber
  Dim Index As Long
  Dim Comparison As Long

  BigFromDecimal Top, Digits
  BigSetSmall Bottom, 1
  For Index = 1 To Abs(Exponent)
    If (Exponent > 0) Then BigMultiplySmall Top, 10 Else BigMultiplySmall Bottom, 10
  Next Index
  'A first guess of the power of two that leaves Precision bits, then at most one step up.
  Power = (BitLength(Top) - BitLength(Bottom) - Precision)
  If (Power < Lowest) Then Power = Lowest
  Do
    BigCopy Scaled, Top
    BigCopy Divisor, Bottom
    If (Power > 0) Then BigShiftLeft Divisor, Power Else BigShiftLeft Scaled, -Power
    BigDivide Scaled, Divisor, Mantissa, Rest
    If (BitLength(Mantissa) <= Precision) Then Exit Do
    Power = (Power + 1)
  Loop
  'Round half to even: twice the rest against the divisor.
  BigShiftLeft Rest, 1
  Comparison = BigCompare(Rest, Divisor)
  If ((Comparison > 0) Or ((Comparison = 0) And IsOdd(Mantissa))) Then
    BigAddSmall Mantissa, 1
    If (BitLength(Mantissa) > Precision) Then
      BigShiftRightOne Mantissa
      Power = (Power + 1)
    End If
  End If
  NearestBinary = (Mantissa.Count > 0)
End Function

'Writes Mantissa * 2^Power (exact in a Double: at most 53 bits) as LLVM's Double constant, 0x and 16 hex digits.
Private Function DoubleHex(Mantissa As BigNumber, ByVal Power As Long) As String
  Dim Value As BigNumber
  Dim Field As Long
  Dim Parts(0 To 3) As Long
  Dim Index As Long
  Dim Text As String

  BigCopy Value, Mantissa
  Do While ((BitLength(Value) < 53) And (Power > -1074))
    BigShiftLeft Value, 1
    Power = (Power - 1)
  Loop
  If (BitLength(Value) = 53) Then Field = (Power + 1075) Else Field = 0
  For Index = 0 To 3
    If (Index < Value.Count) Then Parts(Index) = Value.Limbs(Index)
  Next Index
  'The top 16 bits: 11 of the exponent, then the mantissa's highest 4 (its bit 52, the implied 1, dropped).
  Parts(3) = ((Parts(3) And 15) Or (Field * 16))
  Text = "0x"
  For Index = 3 To 0 Step -1
    Text = Text & Right$("000" & Hex$(Parts(Index)), 4)
  Next Index
  DoubleHex = Text
End Function

'Works out A + B, A - B, A * B or A / B (Operation: "+", "-", "*" or "/") of two Singles or Doubles written as
'FloatBits writes them, exactly, then rounded half to even to a Single (IsSingle) or a Double, as the program's
'own arithmetic would (IEEE). Returns 0 and sets Result, or the error a program would get: 6 when the result is
'too large for its type (or 0 / 0), 11 for a division by zero.
Public Function FloatArithmetic(ByVal Operation As String, ByVal A As String, ByVal B As String, ByVal IsSingle As Boolean, ByRef Result As String) As Long
  Dim NegativeA As Boolean
  Dim NegativeB As Boolean
  Dim MantissaA As BigNumber
  Dim MantissaB As BigNumber
  Dim PowerA As Long
  Dim PowerB As Long
  Dim Mantissa As BigNumber
  Dim Rest As BigNumber
  Dim Power As Long
  Dim Negative As Boolean
  Dim Sticky As Boolean
  Dim Shift As Long

  UnpackFloat A, NegativeA, MantissaA, PowerA
  UnpackFloat B, NegativeB, MantissaB, PowerB
  Select Case Operation
    Case "+", "-"
      If (Operation = "-") Then NegativeB = Not NegativeB
      'Both at the lower power of two, so their sum is exact.
      If (PowerA > PowerB) Then
        BigShiftLeft MantissaA, (PowerA - PowerB)
        Power = PowerB
      Else
        BigShiftLeft MantissaB, (PowerB - PowerA)
        Power = PowerA
      End If
      If (NegativeA = NegativeB) Then
        BigCopy Mantissa, MantissaA
        BigAdd Mantissa, MantissaB
        Negative = NegativeA
      ElseIf (BigCompare(MantissaA, MantissaB) >= 0) Then
        BigCopy Mantissa, MantissaA
        BigSubtract Mantissa, MantissaB
        Negative = NegativeA
      Else
        BigCopy Mantissa, MantissaB
        BigSubtract Mantissa, MantissaA
        Negative = NegativeB
      End If
      'An exact 0 of two numbers of other signs is +0 (IEEE); -0 + -0 stays -0.
      If ((Mantissa.Count = 0) And (NegativeA <> NegativeB)) Then Negative = False
    Case "*"
      BigMultiply MantissaA, MantissaB, Mantissa
      Power = (PowerA + PowerB)
      Negative = (NegativeA <> NegativeB)
    Case Else
      Negative = (NegativeA <> NegativeB)
      If (MantissaB.Count = 0) Then
        If (MantissaA.Count = 0) Then FloatArithmetic = 6 Else FloatArithmetic = 11
        Exit Function
      End If
      'Enough bits for the quotient to have at least 56; what is left over only says it is not exact.
      Shift = (56 + BitLength(MantissaB) - BitLength(MantissaA))
      If (Shift < 0) Then Shift = 0
      BigShiftLeft MantissaA, Shift
      BigDivide MantissaA, MantissaB, Mantissa, Rest
      Sticky = (Rest.Count > 0)
      Power = (PowerA - PowerB - Shift)
  End Select
  If Not PackFloat(Negative, Mantissa, Power, Sticky, IsSingle, Result) Then FloatArithmetic = 6
End Function

'Works out A ^ B of two Doubles (as FloatBits writes them) when B is a whole number from -1100 to 1100: the exact
'power, rounded once to the nearest Double. Returns 0 and sets Result; 6 when it is too large for a Double, 5
'for 0 to a negative power (VB6), or -1 when it is not worked out here: B is no whole number in that range, or
'the exact power would need more than 20000 bits.
Public Function FloatPower(ByVal A As String, ByVal B As String, ByRef Result As String) As Long
  Dim Exponent As String
  Dim Count As Long
  Dim NegativeA As Boolean
  Dim MantissaA As BigNumber
  Dim PowerA As Long
  Dim Mantissa As BigNumber
  Dim Square As BigNumber
  Dim Product As BigNumber
  Dim One As BigNumber
  Dim Rest As BigNumber
  Dim Quotient As BigNumber
  Dim Power As Long
  Dim Shift As Long
  Dim Size As Long
  Dim Remaining As Long
  Dim Negative As Boolean

  If Not FloatIsWhole(B, Exponent) Then
    FloatPower = -1
    Exit Function
  End If
  If (Len(Exponent) > 5) Then
    FloatPower = -1
    Exit Function
  End If
  Count = CLng(Exponent)
  If (Abs(Count) > 1100) Then
    FloatPower = -1
    Exit Function
  End If
  UnpackFloat A, NegativeA, MantissaA, PowerA
  If (MantissaA.Count = 0) Then
    If (Count < 0) Then
      FloatPower = 5
    ElseIf (Count = 0) Then
      Result = "0x3FF0000000000000"
    ElseIf (NegativeA And ((Count Mod 2) = 1)) Then
      Result = "0x8000000000000000"
    Else
      Result = "0x0000000000000000"
    End If
    Exit Function
  End If
  Negative = (NegativeA And ((Abs(Count) Mod 2) = 1))
  'Without the 0 bits at its end, so 2 ^ 1000 is 1 * 2^1000.
  Do While Not IsOdd(MantissaA)
    BigShiftRightOne MantissaA
    PowerA = (PowerA + 1)
  Loop
  'A is from 2^(Size - 1) to below 2^Size: far too large or small results are known without working them out.
  Size = (BitLength(MantissaA) + PowerA)
  If (Count > 0) Then
    If ((Count * (Size - 1)) > 1024) Then
      FloatPower = 6
      Exit Function
    End If
    If ((Count * Size) < -1080) Then
      If Negative Then Result = "0x8000000000000000" Else Result = "0x0000000000000000"
      Exit Function
    End If
  ElseIf (Count < 0) Then
    If ((-Count * Size) < -1024) Then
      FloatPower = 6
      Exit Function
    End If
    If ((-Count * (Size - 1)) > 1080) Then
      If Negative Then Result = "0x8000000000000000" Else Result = "0x0000000000000000"
      Exit Function
    End If
  End If
  If ((Abs(Count) * BitLength(MantissaA)) > 20000) Then
    FloatPower = -1
    Exit Function
  End If
  'Mantissa^|Count| by squaring.
  BigSetSmall Mantissa, 1
  BigCopy Square, MantissaA
  Remaining = Abs(Count)
  Do While (Remaining > 0)
    If ((Remaining Mod 2) = 1) Then
      BigMultiply Mantissa, Square, Product
      BigCopy Mantissa, Product
    End If
    Remaining = (Remaining \ 2)
    If (Remaining > 0) Then
      BigMultiply Square, Square, Product
      BigCopy Square, Product
    End If
  Loop
  Power = (PowerA * Abs(Count))
  If (Count < 0) Then
    '1 / (Mantissa * 2^Power): 1 shifted far enough that the quotient has at least 56 bits.
    Shift = (56 + BitLength(Mantissa))
    BigSetSmall One, 1
    BigShiftLeft One, Shift
    BigDivide One, Mantissa, Quotient, Rest
    BigCopy Mantissa, Quotient
    Power = (-Power - Shift)
  End If
  If Not PackFloat(Negative, Mantissa, Power, (Rest.Count > 0), False, Result) Then FloatPower = 6
End Function

'Works out A ^ B of two Doubles (as FloatBits writes them) as a program does when it runs: the same Double steps
'as the library's Power (std-lib\Math.bas: e^(B * log A) with twice the digits, MathLog and MathExp), each one
'rounded as IEEE rounds it (FloatArithmetic), so a constant has the very bits the program would work out.
'Returns 0 and sets Result, or the error a program would get: 5 for 0 to a negative power or a negative number
'to a power that is not whole, 6 when the result is too large for a Double.
Public Function FloatPowerAsProgram(ByVal A As String, ByVal B As String, ByRef Result As String) As Long
  Dim Size As String
  Dim Negative As Boolean
  Dim Half As String
  Dim LogHigh As String
  Dim LogLow As String
  Dim High As String
  Dim Low As String
  Dim Total As String
  Dim Overflow As Boolean
  Dim Text As String

  If FloatIsZero(B) Then
    Result = "0x3FF0000000000000"
    Exit Function
  End If
  If FloatIsZero(A) Then
    If (FloatCompare(B, FloatZero()) < 0) Then
      FloatPowerAsProgram = 5
      Exit Function
    End If
    Result = FloatZero()
    Exit Function
  End If
  Size = A
  If (FloatCompare(A, FloatZero()) < 0) Then
    If Not FloatIsWhole(B, Text) Then
      FloatPowerAsProgram = 5
      Exit Function
    End If
    Size = FloatNegate(A)
    'Odd whole powers keep the sign; from 2^53 up every Double is even.
    If ((FloatCompare(B, ProgramDouble("9007199254740992#")) < 0) And (FloatCompare(B, FloatNegate(ProgramDouble("9007199254740992#"))) > 0)) Then
      Half = DoubleStep("*", B, ProgramDouble("0.5"))
      Negative = Not FloatIsWhole(Half, Text)
    End If
  End If
  If (FloatCompare(Size, ProgramDouble("1")) = 0) Then
    If Negative Then Result = "0xBFF0000000000000" Else Result = "0x3FF0000000000000"
    Exit Function
  End If
  If Not ((FloatCompare(B, ProgramDouble("1E+19")) < 0) And (FloatCompare(B, FloatNegate(ProgramDouble("1E+19"))) > 0)) Then
    If ((FloatCompare(Size, ProgramDouble("1")) > 0) = (FloatCompare(B, FloatZero()) > 0)) Then
      FloatPowerAsProgram = 6
      Exit Function
    End If
    Result = FloatZero()
    Exit Function
  End If
  DoubleLog Size, LogHigh, LogLow
  DoubleProduct B, LogHigh, High, Low
  Low = DoubleStep("+", Low, DoubleStep("*", B, LogLow))
  Total = DoubleStep("+", High, Low)
  Low = DoubleStep("+", DoubleStep("-", High, Total), Low)
  High = Total
  If Not (FloatCompare(High, ProgramDouble("709.78271289338397")) <= 0) Then
    FloatPowerAsProgram = 6
    Exit Function
  End If
  If (FloatCompare(High, FloatNegate(ProgramDouble("745.2"))) < 0) Then
    Result = FloatZero()
    Exit Function
  End If
  Total = DoubleExp(High, Low, Overflow)
  If Overflow Then
    FloatPowerAsProgram = 6
    Exit Function
  End If
  If Negative Then Result = FloatNegate(Total) Else Result = Total
End Function

'Returns the bits of +0 as FloatBits writes them.
Private Function FloatZero() As String
  FloatZero = "0x0000000000000000"
End Function

'Returns the bits of a Double written in the library's source (as the compiler reads it there).
Private Function ProgramDouble(ByVal Text As String) As String
  Dim Bits As String

  Call FloatBits(Text, Bits)
  ProgramDouble = Bits
End Function

'Returns A + B, A - B, A * B or A / B of two Doubles, rounded as a program rounds it (FloatArithmetic). The
'steps of FloatPowerAsProgram stay far from overflow, as the library's do.
Private Function DoubleStep(ByVal Operation As String, ByVal A As String, ByVal B As String) As String
  Dim Result As String

  Call FloatArithmetic(Operation, A, B, False, Result)
  DoubleStep = Result
End Function

'Returns a whole number (a Long) as the bits of a Double.
Private Function DoubleOfLong(ByVal Number As Long) As String
  DoubleOfLong = FloatFromDecimal(CStr(Number), False)
End Function

'Returns the 11 bits of a Double's exponent (0 for 0 and the numbers below the normal ones).
Private Function DoubleField(ByVal Bits As String) As Long
  DoubleField = ((((HexDigitValue(Mid$(Bits, 3, 1)) * 256) + (HexDigitValue(Mid$(Bits, 4, 1)) * 16)) + HexDigitValue(Mid$(Bits, 5, 1))) And 2047)
End Function

'Returns 2^Exponent as a Double (Exponent from -1022 to 1023), as the library's MathTwo.
Private Function DoubleTwo(ByVal Exponent As Long) As String
  DoubleTwo = "0x" & Right$("00" & Hex$(Exponent + 1023), 3) & "0000000000000"
End Function

'Works out a series as the library writes it, from the inside out: Start, then for each coefficient in turn
'(written as in the library, separated by spaces) that coefficient + X * the value so far.
Private Function DoubleSeries(ByVal Coefficients As String, ByVal X As String, ByVal Start As String) As String
  Dim Position As Long
  Dim Gap As Long
  Dim Value As String

  Value = Start
  Position = 1
  Do While (Position <= Len(Coefficients))
    Gap = InStr(Position, Coefficients, " ")
    If (Gap = 0) Then Gap = (Len(Coefficients) + 1)
    Value = DoubleStep("+", ProgramDouble(Mid$(Coefficients, Position, (Gap - Position))), DoubleStep("*", X, Value))
    Position = (Gap + 1)
  Loop
  DoubleSeries = Value
End Function

'As the library's MathSum: A + B exactly as High + Low.
Private Sub DoubleSum(ByVal A As String, ByVal B As String, ByRef High As String, ByRef Low As String)
  Dim Back As String

  High = DoubleStep("+", A, B)
  Back = DoubleStep("-", High, A)
  Low = DoubleStep("+", DoubleStep("-", A, DoubleStep("-", High, Back)), DoubleStep("-", B, Back))
End Sub

'As the library's MathProduct: A * B exactly as High + Low (Dekker).
Private Sub DoubleProduct(ByVal A As String, ByVal B As String, ByRef High As String, ByRef Low As String)
  Dim Splitter As String
  Dim Big As String
  Dim AHigh As String
  Dim ALow As String
  Dim BHigh As String
  Dim BLow As String

  Splitter = ProgramDouble("134217729#")
  Big = DoubleStep("*", Splitter, A)
  AHigh = DoubleStep("-", Big, DoubleStep("-", Big, A))
  ALow = DoubleStep("-", A, AHigh)
  Big = DoubleStep("*", Splitter, B)
  BHigh = DoubleStep("-", Big, DoubleStep("-", Big, B))
  BLow = DoubleStep("-", B, BHigh)
  High = DoubleStep("*", A, B)
  Low = DoubleStep("-", DoubleStep("*", AHigh, BHigh), High)
  Low = DoubleStep("+", Low, DoubleStep("*", AHigh, BLow))
  Low = DoubleStep("+", Low, DoubleStep("*", ALow, BHigh))
  Low = DoubleStep("+", Low, DoubleStep("*", ALow, BLow))
End Sub

'As the library's MathAddDouble: (AHigh + ALow) + (BHigh + BLow) into High + Low.
Private Sub DoubleAddTwice(ByVal AHigh As String, ByVal ALow As String, ByVal BHigh As String, ByVal BLow As String, ByRef High As String, ByRef Low As String)
  Dim Sum As String
  Dim Rest As String

  DoubleSum AHigh, BHigh, Sum, Rest
  Rest = DoubleStep("+", Rest, DoubleStep("+", ALow, BLow))
  High = DoubleStep("+", Sum, Rest)
  Low = DoubleStep("+", DoubleStep("-", Sum, High), Rest)
End Sub

'As the library's MathMultiply: (AHigh + ALow) * (BHigh + BLow) into High + Low.
Private Sub DoubleMultiplyTwice(ByVal AHigh As String, ByVal ALow As String, ByVal BHigh As String, ByVal BLow As String, ByRef High As String, ByRef Low As String)
  Dim Product As String
  Dim Rest As String

  DoubleProduct AHigh, BHigh, Product, Rest
  Rest = DoubleStep("+", Rest, DoubleStep("+", DoubleStep("*", AHigh, BLow), DoubleStep("*", ALow, BHigh)))
  High = DoubleStep("+", Product, Rest)
  Low = DoubleStep("+", DoubleStep("-", Product, High), Rest)
End Sub

'As the library's MathDivide: (AHigh + ALow) / (BHigh + BLow) into High + Low.
Private Sub DoubleDivideTwice(ByVal AHigh As String, ByVal ALow As String, ByVal BHigh As String, ByVal BLow As String, ByRef High As String, ByRef Low As String)
  Dim Quotient As String
  Dim Product As String
  Dim Rest As String
  Dim Remainder As String

  Quotient = DoubleStep("/", AHigh, BHigh)
  DoubleProduct Quotient, BHigh, Product, Rest
  Remainder = DoubleStep("-", DoubleStep("-", AHigh, Product), Rest)
  Remainder = DoubleStep("-", DoubleStep("+", Remainder, ALow), DoubleStep("*", Quotient, BLow))
  Rest = DoubleStep("/", Remainder, BHigh)
  High = DoubleStep("+", Quotient, Rest)
  Low = DoubleStep("+", DoubleStep("-", Quotient, High), Rest)
End Sub

'As the library's MathLog: the natural logarithm of a Double above 0 as High + Low.
Private Sub DoubleLog(ByVal Number As String, ByRef High As String, ByRef Low As String)
  Dim Field As Long
  Dim Exponent As Long
  Dim Scaled As String
  Dim Part As String
  Dim BottomHigh As String
  Dim BottomLow As String
  Dim SHigh As String
  Dim SLow As String
  Dim SquareHigh As String
  Dim SquareLow As String
  Dim CubeHigh As String
  Dim CubeLow As String
  Dim Square As String
  Dim Series As String
  Dim TermHigh As String
  Dim TermLow As String
  Dim SumHigh As String
  Dim SumLow As String

  Field = DoubleField(Number)
  If (Field = 0) Then
    Number = DoubleStep("*", Number, ProgramDouble("18014398509481984#"))
    Field = DoubleField(Number)
    Exponent = -54
  End If
  Exponent = (Exponent + (Field - 1023))
  'Its bits with the exponent of 1 (the mantissa from 1 to below 2).
  Scaled = "0x3FF" & Mid$(Number, 6)
  If (FloatCompare(Scaled, ProgramDouble("1.4142135623730951")) > 0) Then
    Scaled = DoubleStep("*", Scaled, ProgramDouble("0.5"))
    Exponent = (Exponent + 1)
  End If
  Part = DoubleStep("-", Scaled, ProgramDouble("1"))
  DoubleSum ProgramDouble("2"), Part, BottomHigh, BottomLow
  DoubleDivideTwice Part, FloatZero(), BottomHigh, BottomLow, SHigh, SLow
  DoubleMultiplyTwice SHigh, SLow, SHigh, SLow, SquareHigh, SquareLow
  DoubleMultiplyTwice SquareHigh, SquareLow, SHigh, SLow, CubeHigh, CubeLow
  DoubleMultiplyTwice CubeHigh, CubeLow, ProgramDouble("0.66666666666666663"), ProgramDouble("3.7007434154171886E-17"), TermHigh, TermLow
  Square = SquareHigh
  Series = DoubleSeries("0.080000000000000002 0.086956521739130432 0.095238095238095233 0.10526315789473684 0.11764705882352941 " & _
    "0.13333333333333333 0.15384615384615385 0.18181818181818182 0.22222222222222221 0.2857142857142857 0.40000000000000002", _
    Square, ProgramDouble("0.07407407407407407"))
  DoubleAddTwice DoubleStep("+", SHigh, SHigh), DoubleStep("+", SLow, SLow), TermHigh, TermLow, SumHigh, SumLow
  DoubleAddTwice SumHigh, SumLow, DoubleStep("*", DoubleStep("*", CubeHigh, Square), Series), FloatZero(), SumHigh, SumLow
  DoubleAddTwice DoubleStep("*", DoubleOfLong(Exponent), ProgramDouble("0.69314718055920821")), _
    DoubleStep("*", DoubleOfLong(Exponent), ProgramDouble("7.3710025651677989E-13")), SumHigh, SumLow, High, Low
End Sub

'As the library's MathExp: e^(High + Low), High from -745.2 to 709.78; sets Overflow at 2^1024 or more.
Private Function DoubleExp(ByVal High As String, ByVal Low As String, ByRef Overflow As Boolean) As String
  Dim Whole As Long
  Dim WholeBits As String
  Dim Part As String
  Dim Rest As String
  Dim RestLow As String
  Dim Square As String
  Dim SquareLow As String
  Dim Series As String
  Dim Sum As String
  Dim SumLow As String
  Dim Total As String
  Dim TotalLow As String
  Dim Value As String
  Dim Text As String

  'Storing a Double in a Long rounds it half to even.
  Call FloatToDecimal(DoubleStep("*", High, ProgramDouble("1.4426950408889634")), Text)
  Whole = CLng(Text)
  WholeBits = DoubleOfLong(Whole)
  Part = DoubleStep("-", High, DoubleStep("*", WholeBits, ProgramDouble("0.69314718055920821")))
  Rest = DoubleStep("-", Part, DoubleStep("*", WholeBits, ProgramDouble("7.3710025651677989E-13")))
  RestLow = DoubleStep("+", DoubleStep("-", DoubleStep("-", Part, Rest), DoubleStep("*", WholeBits, ProgramDouble("7.3710025651677989E-13"))), Low)
  DoubleProduct Rest, Rest, Square, SquareLow
  Series = DoubleSeries("2.08767569878681E-09 2.505210838544172E-08 2.7557319223985888E-07 2.7557319223985893E-06 " & _
    "2.4801587301587302E-05 0.00019841269841269841 0.0013888888888888889 0.0083333333333333332 0.041666666666666664 " & _
    "0.16666666666666666", Rest, ProgramDouble("1.6059043836821613E-10"))
  Series = DoubleStep("*", DoubleStep("*", Square, Rest), Series)
  DoubleSum ProgramDouble("1"), Rest, Sum, SumLow
  DoubleSum Sum, DoubleStep("*", Square, ProgramDouble("0.5")), Total, TotalLow
  Series = DoubleStep("+", Series, DoubleStep("*", SquareLow, ProgramDouble("0.5")))
  Value = DoubleStep("+", DoubleStep("+", ProgramDouble("1"), Rest), DoubleStep("*", Square, ProgramDouble("0.5")))
  Value = DoubleStep("*", RestLow, DoubleStep("+", Value, Series))
  Value = DoubleStep("+", DoubleStep("+", TotalLow, SumLow), DoubleStep("+", Series, Value))
  Value = DoubleStep("+", Total, Value)
  If (Whole > 1023) Then
    If Not (FloatCompare(Value, ProgramDouble("1")) < 0) Then
      Overflow = True
      Exit Function
    End If
    DoubleExp = DoubleStep("*", DoubleStep("*", Value, ProgramDouble("2")), DoubleTwo(Whole - 1))
  ElseIf (Whole < -1022) Then
    DoubleExp = DoubleStep("*", DoubleStep("*", Value, DoubleTwo(Whole + 54)), ProgramDouble("5.5511151231257827E-17"))
  Else
    DoubleExp = DoubleStep("*", Value, DoubleTwo(Whole))
  End If
End Function

'Returns -1, 0 or 1 as A is below, equal to or above B (Singles or Doubles as FloatBits writes them; -0 is 0).
Public Function FloatCompare(ByVal A As String, ByVal B As String) As Long
  Dim NegativeA As Boolean
  Dim NegativeB As Boolean
  Dim MantissaA As BigNumber
  Dim MantissaB As BigNumber
  Dim PowerA As Long
  Dim PowerB As Long

  UnpackFloat A, NegativeA, MantissaA, PowerA
  UnpackFloat B, NegativeB, MantissaB, PowerB
  If (MantissaA.Count = 0) Then NegativeA = False
  If (MantissaB.Count = 0) Then NegativeB = False
  If (NegativeA <> NegativeB) Then
    If NegativeA Then FloatCompare = -1 Else FloatCompare = 1
    Exit Function
  End If
  If (MantissaA.Count = 0) Or (MantissaB.Count = 0) Then
    'One is 0 (both of the same sign, so the other is not below it when it is positive).
    FloatCompare = BigCompare(MantissaA, MantissaB)
  ElseIf (PowerA > PowerB) Then
    BigShiftLeft MantissaA, (PowerA - PowerB)
    FloatCompare = BigCompare(MantissaA, MantissaB)
  Else
    BigShiftLeft MantissaB, (PowerB - PowerA)
    FloatCompare = BigCompare(MantissaA, MantissaB)
  End If
  If NegativeA Then FloatCompare = -FloatCompare
End Function

'Returns -A of a Single or Double as FloatBits writes it (its sign bit turned over, so -0 too, as a program does).
Public Function FloatNegate(ByVal A As String) As String
  Dim Top As Long

  Top = HexDigitValue(Mid$(A, 3, 1))
  If (Top >= 8) Then Top = (Top - 8) Else Top = (Top + 8)
  FloatNegate = "0x" & Hex$(Top) & Mid$(A, 4)
End Function

'Tells whether a Single or Double is 0 (or -0).
Public Function FloatIsZero(ByVal A As String) As Boolean
  FloatIsZero = ((Mid$(A, 4) = "000000000000000") And ((Mid$(A, 3, 1) = "0") Or (Mid$(A, 3, 1) = "8")))
End Function

'Rounds a Double (as FloatBits writes it) half to even to a Single, written the same way. Returns False when
'it is too large for a Single.
Public Function FloatToSingle(ByVal A As String, ByRef Result As String) As Boolean
  Dim Negative As Boolean
  Dim Mantissa As BigNumber
  Dim Power As Long

  UnpackFloat A, Negative, Mantissa, Power
  FloatToSingle = PackFloat(Negative, Mantissa, Power, False, True, Result)
End Function

'Works out the nearest Single (IsSingle) or Double to a whole number given as decimal text ("-" in front or
'not), written as FloatBits writes it. A whole number of up to 128 bits always fits.
Public Function FloatFromDecimal(ByVal Text As String, ByVal IsSingle As Boolean) As String
  Dim Negative As Boolean
  Dim Mantissa As BigNumber

  If (Left$(Text, 1) = "-") Then
    Negative = True
    Text = Mid$(Text, 2)
  End If
  BigFromDecimal Mantissa, Text
  Call PackFloat(Negative, Mantissa, 0, False, IsSingle, FloatFromDecimal)
End Function

'Rounds a Single or Double (as FloatBits writes it) half to even to a whole number, as a program does (2.5 is
'2, 3.5 is 4), and sets Text to it as decimal text ("-" in front when it is below 0). Returns False when it has
'more than 64 bits (it is far outside a LongLong).
Public Function FloatToDecimal(ByVal A As String, ByRef Text As String) As Boolean
  FloatToDecimal = FloatScaledToDecimal(A, 1, Text)
End Function

'Writes a Single or Double (as FloatBits writes it) as CStr does in a program (Strings.StringFromFloat): its
'exact value rounded halves away from zero to Precision significant digits (15 for a Double, 7 for a Single),
'without zeros at the end; with an exponent (1E+15, 1.5E-07) from 10^Precision up, and below 1 when the digits
'would reach past Precision places after the point. Zero (also -0) is "0".
Public Function FloatToText(ByVal A As String, ByVal Precision As Long) As String
  Dim Negative As Boolean
  Dim Mantissa As BigNumber
  Dim Power As Long
  Dim Digits As String
  Dim Exponent As Long
  Dim Index As Long
  Dim Used As Long
  Dim Text As String
  Dim ExponentText As String

  UnpackFloat A, Negative, Mantissa, Power
  If (Mantissa.Count = 0) Then
    FloatToText = "0"
    Exit Function
  End If
  'The exact value as Digits times 10^(Exponent - Len(Digits) + 1): Mantissa * 2^Power is Mantissa * 5^-Power
  'divided by 10^-Power when Power is below 0.
  If (Power >= 0) Then
    BigShiftLeft Mantissa, Power
    Digits = BigToDecimal(Mantissa)
    Exponent = (Len(Digits) - 1)
  Else
    For Index = 1 To -Power
      BigMultiplySmall Mantissa, 5
    Next Index
    Digits = BigToDecimal(Mantissa)
    Exponent = ((Len(Digits) - 1) + Power)
  End If
  If (Len(Digits) > Precision) Then
    If (AscW(Mid$(Digits, (Precision + 1), 1)) >= 53) Then
      Digits = DigitsPlusOne(Left$(Digits, Precision))
      If (Len(Digits) > Precision) Then
        Digits = Left$(Digits, Precision)
        Exponent = (Exponent + 1)
      End If
    Else
      Digits = Left$(Digits, Precision)
    End If
  End If
  Used = Len(Digits)
  Do While ((Used > 1) And (Mid$(Digits, Used, 1) = "0"))
    Used = (Used - 1)
  Loop
  Digits = Left$(Digits, Used)
  If ((Exponent >= Precision) Or ((Exponent < 0) And (((-Exponent - 1) + Used) > Precision))) Then
    Text = Left$(Digits, 1)
    If (Used > 1) Then Text = Text & "." & Mid$(Digits, 2)
    If (Exponent < 0) Then
      Text = Text & "E-"
      Exponent = -Exponent
    Else
      Text = Text & "E+"
    End If
    ExponentText = CStr(Exponent)
    If (Len(ExponentText) < 2) Then ExponentText = "0" & ExponentText
    Text = Text & ExponentText
  ElseIf (Exponent >= 0) Then
    If (Used > (Exponent + 1)) Then
      Text = Left$(Digits, (Exponent + 1)) & "." & Mid$(Digits, (Exponent + 2))
    Else
      Text = Digits & String$(((Exponent + 1) - Used), "0")
    End If
  Else
    Text = "0." & String$((-Exponent - 1), "0") & Digits
  End If
  If Negative Then Text = "-" & Text
  FloatToText = Text
End Function

'Cuts a Single or Double (as FloatBits writes it) to a whole number toward zero (2.9 is 2, -2.9 is -2), and sets
'Text to it as decimal text ("-" in front when it is below 0). Returns False when it has more than 64 bits.
Public Function FloatTruncatedToDecimal(ByVal A As String, ByRef Text As String) As Boolean
  Dim Negative As Boolean
  Dim Mantissa As BigNumber
  Dim Power As Long
  Dim Quotient As BigNumber
  Dim Rest As BigNumber

  UnpackFloat A, Negative, Mantissa, Power
  If (Power >= 0) Then
    If ((BitLength(Mantissa) + Power) > 64) Then Exit Function
    BigShiftLeft Mantissa, Power
  Else
    BigSplit Mantissa, -Power, Quotient, Rest
    BigCopy Mantissa, Quotient
  End If
  Text = BigToDecimal(Mantissa)
  If (Negative And (Text <> "0")) Then Text = "-" & Text
  FloatTruncatedToDecimal = True
End Function

'Rounds a Single or Double (as FloatBits writes it) to a Currency as a program does: its exact value in
'1/10000ths, rounded half to even (VB6: 0.00015 is 0.0001, that Double being just below the half), and sets Text
'to that whole number as decimal text. Returns False when it has more than 64 bits (far outside a Currency).
Public Function FloatToCurrency(ByVal A As String, ByRef Text As String) As Boolean
  FloatToCurrency = FloatScaledToDecimal(A, 10000, Text)
End Function

'Rounds a Single or Double (as FloatBits writes it) times Factor half to even to a whole number, and sets Text to
'it as decimal text. Returns False when it has more than 64 bits.
Private Function FloatScaledToDecimal(ByVal A As String, ByVal Factor As Long, ByRef Text As String) As Boolean
  Dim Negative As Boolean
  Dim Mantissa As BigNumber
  Dim Power As Long
  Dim Divisor As BigNumber
  Dim Quotient As BigNumber
  Dim Rest As BigNumber
  Dim Comparison As Long

  UnpackFloat A, Negative, Mantissa, Power
  If (Factor <> 1) Then BigMultiplySmall Mantissa, Factor
  If (Power >= 0) Then
    If ((BitLength(Mantissa) + Power) > 64) Then Exit Function
    BigShiftLeft Mantissa, Power
  Else
    BigSetSmall Divisor, 1
    BigShiftLeft Divisor, -Power
    BigSplit Mantissa, -Power, Quotient, Rest
    BigShiftLeft Rest, 1
    Comparison = BigCompare(Rest, Divisor)
    If ((Comparison > 0) Or ((Comparison = 0) And IsOdd(Quotient))) Then BigAddSmall Quotient, 1
    BigCopy Mantissa, Quotient
  End If
  Text = BigToDecimal(Mantissa)
  If (Negative And (Text <> "0")) Then Text = "-" & Text
  FloatScaledToDecimal = True
End Function

'Tells whether a Single or Double (as FloatBits writes it) is a whole number, and sets Text to it as decimal text
'when it is one of at most 64 bits.
Private Function FloatIsWhole(ByVal A As String, ByRef Text As String) As Boolean
  Dim Negative As Boolean
  Dim Mantissa As BigNumber
  Dim Power As Long
  Dim Quotient As BigNumber
  Dim Rest As BigNumber

  UnpackFloat A, Negative, Mantissa, Power
  If (Power < 0) Then
    BigSplit Mantissa, -Power, Quotient, Rest
    If (Rest.Count > 0) Then Exit Function
  End If
  If Not FloatToDecimal(A, Text) Then Text = "99999999"
  FloatIsWhole = True
End Function

'Splits a Single or Double written as FloatBits writes it (0x and 16 hex digits of a Double) into its sign and
'Mantissa * 2^Power (Mantissa 0 for zero).
Private Sub UnpackFloat(ByVal Bits As String, ByRef Negative As Boolean, Mantissa As BigNumber, ByRef Power As Long)
  Dim Parts(0 To 3) As Long
  Dim Index As Long
  Dim Position As Long
  Dim Field As Long

  For Index = 0 To 3
    For Position = 1 To 4
      Parts(3 - Index) = ((Parts(3 - Index) * 16) + HexDigitValue(Mid$(Bits, (2 + (Index * 4) + Position), 1)))
    Next Position
  Next Index
  Negative = (Parts(3) >= 32768)
  Field = ((Parts(3) \ 16) And 2047)
  Parts(3) = (Parts(3) And 15)
  If (Field > 0) Then
    Parts(3) = (Parts(3) Or 16)
    Power = (Field - 1075)
  Else
    Power = -1074
  End If
  ReDim Mantissa.Limbs(0 To 3) As Long
  For Index = 0 To 3
    Mantissa.Limbs(Index) = Parts(Index)
  Next Index
  Mantissa.Count = 4
  TrimBig Mantissa
End Sub

'Rounds Mantissa * 2^Power (and a little more when Sticky: some part below its lowest bit) half to even to a
'Single (IsSingle) or Double, with IEEE's subnormal numbers below the smallest normal one, and writes it as
'FloatBits does, with its sign (Negative). Returns False when it is too large for the type.
Private Function PackFloat(ByVal Negative As Boolean, Mantissa As BigNumber, ByVal Power As Long, ByVal Sticky As Boolean, ByVal IsSingle As Boolean, ByRef Bits As String) As Boolean
  Dim Precision As Long
  Dim Lowest As Long
  Dim Highest As Long
  Dim Shift As Long
  Dim Divisor As BigNumber
  Dim Quotient As BigNumber
  Dim Rest As BigNumber
  Dim Comparison As Long

  If IsSingle Then
    Precision = 24
    Lowest = -149
    Highest = 127
  Else
    Precision = 53
    Lowest = -1074
    Highest = 1023
  End If
  BigCopy Quotient, Mantissa
  Shift = (BitLength(Mantissa) - Precision)
  If ((Power + Shift) < Lowest) Then Shift = (Lowest - Power)
  If (Shift > 0) Then
    BigSetSmall Divisor, 1
    BigShiftLeft Divisor, Shift
    BigSplit Mantissa, Shift, Quotient, Rest
    BigShiftLeft Rest, 1
    Comparison = BigCompare(Rest, Divisor)
    If ((Comparison > 0) Or ((Comparison = 0) And (Sticky Or IsOdd(Quotient)))) Then
      BigAddSmall Quotient, 1
      If (BitLength(Quotient) > Precision) Then
        BigShiftRightOne Quotient
        Shift = (Shift + 1)
      End If
    End If
    Power = (Power + Shift)
  End If
  If (Quotient.Count = 0) Then
    If Negative Then Bits = "0x8000000000000000" Else Bits = "0x0000000000000000"
    PackFloat = True
    Exit Function
  End If
  If ((BitLength(Quotient) + Power - 1) > Highest) Then Exit Function
  Bits = DoubleHex(Quotient, Power)
  If Negative Then Bits = FloatNegate(Bits)
  PackFloat = True
End Function

'Returns the value of a hex digit (0 to 9, A to F: Hex$ writes capitals).
Private Function HexDigitValue(ByVal Digit As String) As Long
  Dim Code As Long

  Code = AscW(Digit)
  If (Code >= 65) Then HexDigitValue = (Code - 55) Else HexDigitValue = (Code - 48)
End Function

'Returns a big number as decimal text ("0" for zero).
Private Function BigToDecimal(Number As BigNumber) As String
  Dim Value As BigNumber
  Dim Index As Long
  Dim Remainder As Long
  Dim Text As String

  BigCopy Value, Number
  If (Value.Count = 0) Then
    BigToDecimal = "0"
    Exit Function
  End If
  Do While (Value.Count > 0)
    Remainder = 0
    For Index = (Value.Count - 1) To 0 Step -1
      Remainder = ((Remainder * LIMB) + Value.Limbs(Index))
      Value.Limbs(Index) = (Remainder \ 10)
      Remainder = (Remainder Mod 10)
    Next Index
    TrimBig Value
    Text = CStr(Remainder) & Text
  Loop
  BigToDecimal = Text
End Function

'Splits a big number at bit Shift (above 0): Quotient is it divided by 2^Shift, Rest what is left (its lowest
'Shift bits).
Private Sub BigSplit(Number As BigNumber, ByVal Shift As Long, Quotient As BigNumber, Rest As BigNumber)
  Dim Whole As Long
  Dim Part As Long
  Dim Index As Long
  Dim Count As Long
  Dim Back As BigNumber

  Whole = (Shift \ 16)
  Part = (Shift Mod 16)
  Count = (Number.Count - Whole)
  If (Count <= 0) Then
    BigSetSmall Quotient, 0
    BigCopy Rest, Number
    Exit Sub
  End If
  ReDim Quotient.Limbs(0 To (Count - 1)) As Long
  For Index = 0 To (Count - 1)
    Quotient.Limbs(Index) = (Number.Limbs(Index + Whole) \ PowerOfTwo(Part))
    If ((Index + Whole + 1) < Number.Count) Then
      Quotient.Limbs(Index) = (Quotient.Limbs(Index) Or ((Number.Limbs(Index + Whole + 1) And (PowerOfTwo(Part) - 1)) * PowerOfTwo(16 - Part)))
    End If
  Next Index
  Quotient.Count = Count
  TrimBig Quotient
  BigCopy Back, Quotient
  BigShiftLeft Back, Shift
  BigCopy Rest, Number
  BigSubtract Rest, Back
End Sub

'Adds B to A.
Private Sub BigAdd(A As BigNumber, B As BigNumber)
  Dim Index As Long
  Dim Carry As Long
  Dim Value As Long
  Dim Count As Long

  Count = A.Count
  If (B.Count > Count) Then Count = B.Count
  BigReserve A, (Count + 1)
  For Index = A.Count To Count
    A.Limbs(Index) = 0
  Next Index
  For Index = 0 To (Count - 1)
    Value = (A.Limbs(Index) + Carry)
    If (Index < B.Count) Then Value = (Value + B.Limbs(Index))
    A.Limbs(Index) = (Value And (LIMB - 1))
    Carry = (Value \ LIMB)
  Next Index
  A.Limbs(Count) = Carry
  A.Count = (Count + 1)
  TrimBig A
End Sub

'Sets Product to A * B: each 16-bit limb of B as two bytes, so every step fits a Long.
Private Sub BigMultiply(A As BigNumber, B As BigNumber, Product As BigNumber)
  Dim Index As Long
  Dim Part As BigNumber

  BigSetSmall Product, 0
  For Index = 0 To (B.Count - 1)
    BigCopy Part, A
    BigMultiplySmall Part, (B.Limbs(Index) And 255)
    BigShiftLeft Part, (Index * 16)
    BigAdd Product, Part
    BigCopy Part, A
    BigMultiplySmall Part, (B.Limbs(Index) \ 256)
    BigShiftLeft Part, ((Index * 16) + 8)
    BigAdd Product, Part
  Next Index
End Sub

'Sets a big number to a small one (0 to 65535).
Private Sub BigSetSmall(Number As BigNumber, ByVal Value As Long)
  ReDim Number.Limbs(0 To 0) As Long
  Number.Limbs(0) = Value
  If (Value = 0) Then Number.Count = 0 Else Number.Count = 1
End Sub

'Reads decimal digits into a big number.
Private Sub BigFromDecimal(Number As BigNumber, ByVal Digits As String)
  Dim Index As Long

  BigSetSmall Number, 0
  For Index = 1 To Len(Digits)
    BigMultiplySmall Number, 10
    BigAddSmall Number, (AscW(Mid$(Digits, Index, 1)) - 48)
  Next Index
End Sub

'Copies a big number.
Private Sub BigCopy(Target As BigNumber, Source As BigNumber)
  Dim Index As Long

  If (Source.Count = 0) Then
    BigSetSmall Target, 0
    Exit Sub
  End If
  ReDim Target.Limbs(0 To (Source.Count - 1)) As Long
  For Index = 0 To (Source.Count - 1)
    Target.Limbs(Index) = Source.Limbs(Index)
  Next Index
  Target.Count = Source.Count
End Sub

'Makes room for Count limbs, keeping those there (the new ones are 0).
Private Sub BigReserve(Number As BigNumber, ByVal Count As Long)
  If (Count > (UBound(Number.Limbs) + 1)) Then ReDim Preserve Number.Limbs(0 To (Count + 7)) As Long
End Sub

'Multiplies a big number by a small one (0 to 32767).
Private Sub BigMultiplySmall(Number As BigNumber, ByVal Factor As Long)
  Dim Index As Long
  Dim Carry As Long
  Dim Value As Long

  For Index = 0 To (Number.Count - 1)
    Value = ((Number.Limbs(Index) * Factor) + Carry)
    Number.Limbs(Index) = (Value And (LIMB - 1))
    Carry = (Value \ LIMB)
  Next Index
  If (Carry > 0) Then
    BigReserve Number, (Number.Count + 1)
    Number.Limbs(Number.Count) = Carry
    Number.Count = (Number.Count + 1)
  End If
  If (Factor = 0) Then Number.Count = 0
End Sub

'Adds a small number (0 to 65535) to a big one.
Private Sub BigAddSmall(Number As BigNumber, ByVal Value As Long)
  Dim Index As Long

  Index = 0
  Do While (Value > 0)
    If (Index = Number.Count) Then
      BigReserve Number, (Number.Count + 1)
      Number.Limbs(Index) = 0
      Number.Count = (Number.Count + 1)
    End If
    Value = (Value + Number.Limbs(Index))
    Number.Limbs(Index) = (Value And (LIMB - 1))
    Value = (Value \ LIMB)
    Index = (Index + 1)
  Loop
End Sub

'Multiplies a big number by 2^Shift.
Private Sub BigShiftLeft(Number As BigNumber, ByVal Shift As Long)
  Dim Whole As Long
  Dim Part As Long
  Dim Index As Long
  Dim Carry As Long
  Dim Value As Long

  If ((Number.Count = 0) Or (Shift <= 0)) Then Exit Sub
  Whole = (Shift \ 16)
  Part = (Shift Mod 16)
  If (Whole > 0) Then
    BigReserve Number, (Number.Count + Whole)
    For Index = (Number.Count - 1) To 0 Step -1
      Number.Limbs(Index + Whole) = Number.Limbs(Index)
    Next Index
    For Index = 0 To (Whole - 1)
      Number.Limbs(Index) = 0
    Next Index
    Number.Count = (Number.Count + Whole)
  End If
  If (Part > 0) Then
    'At most 15 bits at a time, so a limb times 2^Part plus the carry fits a Long.
    For Index = 0 To (Number.Count - 1)
      Value = ((Number.Limbs(Index) * PowerOfTwo(Part)) + Carry)
      Number.Limbs(Index) = (Value And (LIMB - 1))
      Carry = (Value \ LIMB)
    Next Index
    If (Carry > 0) Then
      BigReserve Number, (Number.Count + 1)
      Number.Limbs(Number.Count) = Carry
      Number.Count = (Number.Count + 1)
    End If
  End If
End Sub

'Halves a big number, dropping the lowest bit.
Private Sub BigShiftRightOne(Number As BigNumber)
  Dim Index As Long

  For Index = 0 To (Number.Count - 1)
    Number.Limbs(Index) = (Number.Limbs(Index) \ 2)
    If (Index < (Number.Count - 1)) Then
      If ((Number.Limbs(Index + 1) And 1) <> 0) Then Number.Limbs(Index) = (Number.Limbs(Index) Or 32768)
    End If
  Next Index
  TrimBig Number
End Sub

'Drops the highest limbs that are 0.
Private Sub TrimBig(Number As BigNumber)
  Do While (Number.Count > 0)
    If (Number.Limbs(Number.Count - 1) <> 0) Then Exit Do
    Number.Count = (Number.Count - 1)
  Loop
End Sub

'Returns -1, 0 or 1 as A is below, equal to or above B.
Private Function BigCompare(A As BigNumber, B As BigNumber) As Long
  Dim Index As Long

  If (A.Count <> B.Count) Then
    If (A.Count < B.Count) Then BigCompare = -1 Else BigCompare = 1
    Exit Function
  End If
  For Index = (A.Count - 1) To 0 Step -1
    If (A.Limbs(Index) <> B.Limbs(Index)) Then
      If (A.Limbs(Index) < B.Limbs(Index)) Then BigCompare = -1 Else BigCompare = 1
      Exit Function
    End If
  Next Index
End Function

'Subtracts B from A (A is not below B).
Private Sub BigSubtract(A As BigNumber, B As BigNumber)
  Dim Index As Long
  Dim Borrow As Long
  Dim Value As Long

  For Index = 0 To (A.Count - 1)
    Value = (A.Limbs(Index) - Borrow)
    If (Index < B.Count) Then Value = (Value - B.Limbs(Index))
    If (Value < 0) Then
      Value = (Value + LIMB)
      Borrow = 1
    Else
      Borrow = 0
    End If
    A.Limbs(Index) = Value
  Next Index
  TrimBig A
End Sub

'Divides Top by Bottom (not zero): Quotient and Rest. The quotient is worked out a bit at a time, from the
'highest bit it can have.
Private Sub BigDivide(Top As BigNumber, Bottom As BigNumber, Quotient As BigNumber, Rest As BigNumber)
  Dim Shift As Long
  Dim Shifted As BigNumber

  BigSetSmall Quotient, 0
  BigCopy Rest, Top
  Shift = (BitLength(Top) - BitLength(Bottom))
  Do While (Shift >= 0)
    BigCopy Shifted, Bottom
    BigShiftLeft Shifted, Shift
    If (BigCompare(Rest, Shifted) >= 0) Then
      BigSubtract Rest, Shifted
      SetBit Quotient, Shift
    End If
    Shift = (Shift - 1)
  Loop
End Sub

'Sets bit Bit of a big number.
Private Sub SetBit(Number As BigNumber, ByVal Bit As Long)
  Dim Index As Long
  Dim Position As Long

  Position = (Bit \ 16)
  If (Position >= Number.Count) Then
    BigReserve Number, (Position + 1)
    For Index = Number.Count To Position
      Number.Limbs(Index) = 0
    Next Index
    Number.Count = (Position + 1)
  End If
  Number.Limbs(Position) = (Number.Limbs(Position) Or PowerOfTwo(Bit Mod 16))
End Sub

'Returns how many bits a big number has (0 for zero).
Private Function BitLength(Number As BigNumber) As Long
  Dim Value As Long

  If (Number.Count = 0) Then Exit Function
  Value = Number.Limbs(Number.Count - 1)
  BitLength = ((Number.Count - 1) * 16)
  Do While (Value > 0)
    BitLength = (BitLength + 1)
    Value = (Value \ 2)
  Loop
End Function

'Returns 2^Bits (0 to 15).
Private Function PowerOfTwo(ByVal Bits As Long) As Long
  Dim Index As Long

  PowerOfTwo = 1
  For Index = 1 To Bits
    PowerOfTwo = (PowerOfTwo * 2)
  Next Index
End Function

'Tells whether a big number is odd.
Private Function IsOdd(Number As BigNumber) As Boolean
  If (Number.Count > 0) Then IsOdd = ((Number.Limbs(0) And 1) <> 0)
End Function
