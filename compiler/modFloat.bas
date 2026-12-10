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
