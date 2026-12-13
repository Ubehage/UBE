Attribute VB_Name = "modWhole"
'Whole numbers of 128 bits with a sign, for working out constant values while compiling. VB6 has no 64-bit
'whole number, so a value is a String of 16 characters, each one byte (0 to 255) of the value in two's
'complement, the lowest byte first.
Option Explicit

Private Const WHOLE_BYTES As Long = 16

'Returns the value of decimal text: digits with "-" in front or not. Overflow is set when it does not fit
'in 128 bits.
Public Function WholeFromDecimal(ByVal Text As String, ByRef Overflow As Boolean) As String
  Dim Negative As Boolean
  Dim Index As Long
  Dim Position As Long
  Dim Carry As Long
  Dim Factor As Long
  Dim Chunk As Long
  Dim Used As Long
  Dim Bytes(0 To 15) As Long
  Dim Result As String

  If (Left$(Text, 1) = "-") Then
    Negative = True
    Text = Mid$(Text, 2)
  End If
  'The magnitude, read without a sign, up to four digits at a time into bytes held as Longs (Used: how many
  'bytes are not 0 yet), made the value's text at the end: a constant's value is worked out once per number,
  'and the Windows API has tens of thousands of them.
  Index = 1
  Do While (Index <= Len(Text))
    Chunk = 0
    Factor = 1
    Do While ((Index <= Len(Text)) And (Factor < 10000&))
      Chunk = ((Chunk * 10&) + (AscW(Mid$(Text, Index, 1)) - 48&))
      Factor = (Factor * 10&)
      Index = (Index + 1)
    Loop
    Carry = Chunk
    Position = 0
    Do While ((Position < Used) Or ((Carry <> 0) And (Position < WHOLE_BYTES)))
      Carry = ((Bytes(Position) * Factor) + Carry)
      Bytes(Position) = (Carry And 255&)
      Carry = (Carry \ 256&)
      Position = (Position + 1)
    Loop
    If (Carry <> 0) Then
      Overflow = True
      Exit Function
    End If
    Used = Position
  Loop
  For Position = 0 To (WHOLE_BYTES - 1)
    Result = Result & ChrW$(Bytes(Position))
  Next Position
  If WholeIsNegative(Result) Then
    'At least 2^127: only -2^127 fits, and its bytes are already those of the result.
    If Not (Negative And (Result = SmallestValue())) Then Overflow = True
    WholeFromDecimal = Result
  ElseIf Negative Then
    WholeFromDecimal = WholeNegate(Result, Overflow)
  Else
    WholeFromDecimal = Result
  End If
End Function

'Returns a value as decimal text, with "-" in front when it is negative.
Public Function WholeToDecimal(ByVal Value As String) As String
  Dim Magnitude As String
  Dim Index As Long
  Dim Remainder As Long
  Dim Result As String

  Magnitude = WholeMagnitude(Value)
  Do
    Remainder = 0
    For Index = (WHOLE_BYTES - 1) To 0 Step -1
      Remainder = ((Remainder * 256&) + ByteAt(Magnitude, Index))
      SetByte Magnitude, Index, (Remainder \ 10&)
      Remainder = (Remainder Mod 10&)
    Next Index
    Result = ChrW$(48& + Remainder) & Result
  Loop Until WholeIsZero(Magnitude)
  If WholeIsNegative(Value) Then Result = "-" & Result
  WholeToDecimal = Result
End Function

'Returns a whole number from a Boolean: True is -1, False is 0.
Public Function WholeFromBoolean(ByVal Truth As Boolean) As String
  If Truth Then WholeFromBoolean = WholeNot(WholeZero()) Else WholeFromBoolean = WholeZero()
End Function

'Returns 0.
Public Function WholeZero() As String
  WholeZero = String$(WHOLE_BYTES, ChrW$(0))
End Function

'Tells whether a value is negative.
Public Function WholeIsNegative(ByVal Value As String) As Boolean
  WholeIsNegative = (ByteAt(Value, (WHOLE_BYTES - 1)) > 127&)
End Function

'Tells whether a value is 0.
Public Function WholeIsZero(ByVal Value As String) As Boolean
  WholeIsZero = (Value = WholeZero())
End Function

'Returns -1, 0 or 1 as A is smaller than, equal to or larger than B.
Public Function WholeCompare(ByVal A As String, ByVal B As String) As Long
  If (WholeIsNegative(A) <> WholeIsNegative(B)) Then
    If WholeIsNegative(A) Then WholeCompare = -1 Else WholeCompare = 1
  ElseIf (A = B) Then
    WholeCompare = 0
  ElseIf IsBelowUnsigned(A, B) Then
    WholeCompare = -1
  Else
    WholeCompare = 1
  End If
End Function

'Returns A + B; Overflow is set when the sum does not fit in 128 bits.
Public Function WholeAdd(ByVal A As String, ByVal B As String, ByRef Overflow As Boolean) As String
  Dim Index As Long
  Dim Carry As Long
  Dim Result As String

  Result = WholeZero()
  For Index = 0 To (WHOLE_BYTES - 1)
    Carry = ((ByteAt(A, Index) + ByteAt(B, Index)) + Carry)
    SetByte Result, Index, (Carry And 255&)
    Carry = (Carry \ 256&)
  Next Index
  If ((WholeIsNegative(A) = WholeIsNegative(B)) And (WholeIsNegative(Result) <> WholeIsNegative(A))) Then Overflow = True
  WholeAdd = Result
End Function

'Returns A - B; Overflow is set when the difference does not fit in 128 bits.
Public Function WholeSubtract(ByVal A As String, ByVal B As String, ByRef Overflow As Boolean) As String
  Dim Index As Long
  Dim Borrow As Long
  Dim Difference As Long
  Dim Result As String

  Result = WholeZero()
  For Index = 0 To (WHOLE_BYTES - 1)
    Difference = ((ByteAt(A, Index) - ByteAt(B, Index)) - Borrow)
    If (Difference < 0) Then
      Difference = (Difference + 256&)
      Borrow = 1
    Else
      Borrow = 0
    End If
    SetByte Result, Index, Difference
  Next Index
  If ((WholeIsNegative(A) <> WholeIsNegative(B)) And (WholeIsNegative(Result) <> WholeIsNegative(A))) Then Overflow = True
  WholeSubtract = Result
End Function

'Returns -A; Overflow is set for the smallest value, whose opposite does not fit.
Public Function WholeNegate(ByVal A As String, ByRef Overflow As Boolean) As String
  WholeNegate = WholeSubtract(WholeZero(), A, Overflow)
End Function

'Returns A * B; Overflow is set when the product does not fit in 128 bits.
Public Function WholeMultiply(ByVal A As String, ByVal B As String, ByRef Overflow As Boolean) As String
  Dim MagnitudeA As String
  Dim MagnitudeB As String
  Dim Product As String
  Dim IndexA As Long
  Dim IndexB As Long
  Dim Carry As Long
  Dim Negative As Boolean
  Dim Result As String
  Dim Ignored As Boolean

  Negative = (WholeIsNegative(A) <> WholeIsNegative(B))
  MagnitudeA = WholeMagnitude(A)
  MagnitudeB = WholeMagnitude(B)
  Product = String$((2 * WHOLE_BYTES), ChrW$(0))
  For IndexA = 0 To (WHOLE_BYTES - 1)
    Carry = 0
    For IndexB = 0 To (WHOLE_BYTES - 1)
      Carry = (((ByteAt(MagnitudeA, IndexA) * ByteAt(MagnitudeB, IndexB)) + ByteAt(Product, (IndexA + IndexB))) + Carry)
      SetByte Product, (IndexA + IndexB), (Carry And 255&)
      Carry = (Carry \ 256&)
    Next IndexB
    SetByte Product, (IndexA + WHOLE_BYTES), Carry
  Next IndexA
  If (Mid$(Product, (WHOLE_BYTES + 1)) <> WholeZero()) Then Overflow = True
  Result = Left$(Product, WHOLE_BYTES)
  If WholeIsNegative(Result) Then
    'The magnitude needs all 128 bits: only -2^127 fits.
    If Not (Negative And (Result = SmallestValue())) Then Overflow = True
  ElseIf Negative Then
    Result = WholeNegate(Result, Ignored)
  End If
  WholeMultiply = Result
End Function

'Works out A \ B (cut toward 0) and A Mod B (with the sign of A), as VB6 does. Failed is set when B is 0
'(error 11) and Overflow when the quotient does not fit (the smallest value \ -1, error 6).
Public Sub WholeDivide(ByVal A As String, ByVal B As String, ByRef Quotient As String, ByRef Remainder As String, ByRef Failed As Boolean, ByRef Overflow As Boolean)
  Dim Dividend As String
  Dim Divisor As String
  Dim Rest As String
  Dim Bits As String
  Dim Index As Long
  Dim Ignored As Boolean

  If WholeIsZero(B) Then
    Failed = True
    Exit Sub
  End If
  Dividend = WholeMagnitude(A)
  Divisor = WholeMagnitude(B)
  Rest = WholeZero()
  Bits = WholeZero()
  'Shift and subtract, one bit at a time from the highest; magnitudes are read without a sign.
  For Index = ((8 * WHOLE_BYTES) - 1) To 0 Step -1
    Rest = ShiftLeftOne(Rest, BitAt(Dividend, Index))
    If Not IsBelowUnsigned(Rest, Divisor) Then
      Rest = WholeSubtract(Rest, Divisor, Ignored)
      Bits = WithBit(Bits, Index)
    End If
  Next Index
  If (WholeIsNegative(A) <> WholeIsNegative(B)) Then
    Quotient = WholeNegate(Bits, Ignored)
  Else
    Quotient = Bits
    If WholeIsNegative(Bits) Then Overflow = True
  End If
  If WholeIsNegative(A) Then Remainder = WholeNegate(Rest, Ignored) Else Remainder = Rest
End Sub

'Returns Not A (every bit turned over).
Public Function WholeNot(ByVal A As String) As String
  Dim Index As Long
  Dim Result As String

  Result = A
  For Index = 0 To (WHOLE_BYTES - 1)
    SetByte Result, Index, (255& - ByteAt(A, Index))
  Next Index
  WholeNot = Result
End Function

'Returns A And B, A Or B or A Xor B as Operation is "and", "or" or "xor".
Public Function WholeBitwise(ByVal A As String, ByVal B As String, ByVal Operation As String) As String
  Dim Index As Long
  Dim ByteA As Long
  Dim ByteB As Long
  Dim Result As String

  Result = A
  For Index = 0 To (WHOLE_BYTES - 1)
    ByteA = ByteAt(A, Index)
    ByteB = ByteAt(B, Index)
    Select Case Operation
      Case "and"
        SetByte Result, Index, (ByteA And ByteB)
      Case "or"
        SetByte Result, Index, (ByteA Or ByteB)
      Case Else
        SetByte Result, Index, (ByteA Xor ByteB)
    End Select
  Next Index
  WholeBitwise = Result
End Function

'Tells whether a value fits between two others (decimal text), both included.
Public Function WholeIsBetween(ByVal Value As String, ByVal Smallest As String, ByVal Largest As String) As Boolean
  Dim Ignored As Boolean

  If (WholeCompare(Value, WholeFromDecimal(Smallest, Ignored)) < 0) Then Exit Function
  If (WholeCompare(Value, WholeFromDecimal(Largest, Ignored)) > 0) Then Exit Function
  WholeIsBetween = True
End Function

'Returns a value from 0 to 2147483647 as a Long (its lowest four bytes).
Public Function WholeToLong(ByVal Value As String) As Long
  WholeToLong = (((ByteAt(Value, 3) * 16777216) + (ByteAt(Value, 2) * 65536)) + ((ByteAt(Value, 1) * 256&) + ByteAt(Value, 0)))
End Function

'Returns -2^127, the smallest value.
Private Function SmallestValue() As String
  SmallestValue = String$((WHOLE_BYTES - 1), ChrW$(0)) & ChrW$(128)
End Function

'Returns the value without its sign, read as 128 bits without a sign (so -2^127 stays as it is).
Private Function WholeMagnitude(ByVal A As String) As String
  Dim Ignored As Boolean

  If WholeIsNegative(A) Then WholeMagnitude = WholeNegate(A, Ignored) Else WholeMagnitude = A
End Function

'Returns byte Index (0 to 15) of a value (read where it is, not copied).
Private Function ByteAt(ByRef Value As String, ByVal Index As Long) As Long
  ByteAt = AscW(Mid$(Value, (Index + 1), 1))
End Function

'Sets byte Index (0 to 15) of a value.
Private Sub SetByte(ByRef Value As String, ByVal Index As Long, ByVal Byte8 As Long)
  Mid$(Value, (Index + 1), 1) = ChrW$(Byte8)
End Sub

'Returns bit Index (0 to 127) of a value: 0 or 1.
Private Function BitAt(ByVal Value As String, ByVal Index As Long) As Long
  BitAt = ((ByteAt(Value, (Index \ 8)) \ BitValue(Index Mod 8)) And 1&)
End Function

'Returns a value with bit Index (0 to 127) set.
Private Function WithBit(ByVal Value As String, ByVal Index As Long) As String
  SetByte Value, (Index \ 8), (ByteAt(Value, (Index \ 8)) Or BitValue(Index Mod 8))
  WithBit = Value
End Function

'Returns 2 to the power of Bit (0 to 7).
Private Function BitValue(ByVal Bit As Long) As Long
  Dim Index As Long

  BitValue = 1
  For Index = 1 To Bit
    BitValue = (BitValue * 2&)
  Next Index
End Function

'Shifts a value one bit up and puts Bit in the lowest bit.
Private Function ShiftLeftOne(ByVal A As String, ByVal Bit As Long) As String
  Dim Index As Long
  Dim Carry As Long
  Dim Shifted As Long
  Dim Result As String

  Result = A
  Carry = Bit
  For Index = 0 To (WHOLE_BYTES - 1)
    Shifted = ((ByteAt(A, Index) * 2&) + Carry)
    SetByte Result, Index, (Shifted And 255&)
    Carry = (Shifted \ 256&)
  Next Index
  ShiftLeftOne = Result
End Function

'Tells whether A is below B, both read as 128 bits without a sign.
Private Function IsBelowUnsigned(ByVal A As String, ByVal B As String) As Boolean
  Dim Index As Long
  Dim ByteA As Long
  Dim ByteB As Long

  For Index = (WHOLE_BYTES - 1) To 0 Step -1
    ByteA = ByteAt(A, Index)
    ByteB = ByteAt(B, Index)
    If (ByteA <> ByteB) Then
      IsBelowUnsigned = (ByteA < ByteB)
      Exit Function
    End If
  Next Index
End Function
