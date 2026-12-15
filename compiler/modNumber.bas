Attribute VB_Name = "modNumber"
'Works out the values of the numbers in UBE source: decimal, hex (&H) and octal (&O), with a type character
'% (Integer), & (Long) or && (LongLong, UBE's own). VB6 has no 64-bit whole number, so values are worked out
'on decimal digits held as text.
Option Explicit

Private Const TWO_TO_16 As String = "65536"
Private Const TWO_TO_32 As String = "4294967296"
Private Const TWO_TO_64 As String = "18446744073709551616"
Private Const LARGEST_16_BITS As String = "65535"
Private Const LARGEST_32_BITS As String = "4294967295"
Private Const LARGEST_64_BITS As String = "18446744073709551615"

'Works out the value of a number as the lexer took it (Text, its form already checked). Returns "" and sets
'Value (decimal text without leading zeros, "-" in front when negative) and TypeCode (the number's type);
'otherwise returns what is wrong with it. As in VB6 (measured 2026-12-08), hex and octal numbers are read
'with a sign: up to 16 bits they are an Integer (&HFFFF = -1), up to 32 bits a Long (&HFFFFFFFF = -1), and
'a type character sets the size (&HFFFF& = 65535); UBE goes on to 64 bits, a LongLong, where VB6 stops.
'A decimal number without a type character is not checked against a range here: after a minus sign it may
'be one beyond the largest Long128. One too large for a LongLong is a Long128 (UBE), also
'9223372036854775808, whose negation is the smallest LongLong.
Public Function ReadNumber(ByVal Text As String, ByRef Value As String, ByRef TypeCode As Long) As String
  Dim Body As String
  Dim Suffix As Long
  Dim Base As Long
  Dim Raw As String
  Dim Bits As Long

  Body = Text
  If (Right$(Body, 2) = "&&") Then
    Suffix = TYPE_LONGLONG
    Body = Left$(Body, (Len(Body) - 2))
  ElseIf (Right$(Body, 1) = "&") Then
    Suffix = TYPE_LONG
    Body = Left$(Body, (Len(Body) - 1))
  ElseIf (Right$(Body, 1) = "%") Then
    Suffix = TYPE_INTEGER
    Body = Left$(Body, (Len(Body) - 1))
  End If
  If (Left$(Body, 1) <> "&") Then
    Value = WithoutLeadingZeros(Body)
    If (Suffix = TYPE_NONE) Then
      If DecimalAtMost(Value, TypeLargest(TYPE_INTEGER)) Then
        TypeCode = TYPE_INTEGER
      ElseIf DecimalAtMost(Value, TypeLargest(TYPE_LONG)) Then
        TypeCode = TYPE_LONG
      ElseIf DecimalAtMost(Value, TypeLargest(TYPE_LONGLONG)) Then
        TypeCode = TYPE_LONGLONG
      Else
        TypeCode = TYPE_LONG128
      End If
    ElseIf Not DecimalAtMost(Value, TypeLargest(Suffix)) Then
      ReadNumber = TooLargeForSuffix(Text, Suffix)
    Else
      TypeCode = Suffix
    End If
    Exit Function
  End If
  If ((Mid$(Body, 2, 1) = "H") Or (Mid$(Body, 2, 1) = "h")) Then Base = 16 Else Base = 8
  Body = WithoutLeadingZeros(Mid$(Body, 3))
  If (((Base = 16) And (Len(Body) > 16)) Or ((Base = 8) And (Len(Body) > 22))) Then
    ReadNumber = TooLarge(Text)
    Exit Function
  End If
  Raw = DigitsToDecimal(Body, Base)
  If (Suffix <> TYPE_NONE) Then
    Bits = TypeBits(Suffix)
    If Not DecimalAtMost(Raw, LargestOfBits(Bits)) Then
      ReadNumber = TooLargeForSuffix(Text, Suffix)
      Exit Function
    End If
  ElseIf DecimalAtMost(Raw, LARGEST_16_BITS) Then
    Bits = 16
  ElseIf DecimalAtMost(Raw, LARGEST_32_BITS) Then
    Bits = 32
  ElseIf DecimalAtMost(Raw, LARGEST_64_BITS) Then
    Bits = 64
  Else
    ReadNumber = TooLarge(Text)
    Exit Function
  End If
  TypeCode = TypeOfBits(Bits)
  If DecimalAtMost(Raw, TypeLargest(TypeCode)) Then
    Value = Raw
  Else
    Value = "-" & DecimalSubtract(PowerOfBits(Bits), Raw)
  End If
End Function

'Returns the value of a number node as decimal text ("-" in front when negative).
Public Function NumberValue(Unit As SourceUnit, ByVal Node As Long) As String
  Dim Value As String
  Dim TypeCode As Long

  Call ReadNumber(NumberText(Unit, Node), Value, TypeCode)
  NumberValue = Value
End Function

'Returns a number node's text as written: its token's, or for one the compiler made (Extra 0: a file
'statement's codes, modParser's MakeNumber) the digits in its Value.
Public Function NumberText(Unit As SourceUnit, ByVal Node As Long) As String
  If (Unit.Nodes(Node).Extra = 0) Then
    NumberText = Unit.Nodes(Node).Value
  Else
    NumberText = TokenText(Unit, Unit.Nodes(Node).Extra)
  End If
End Function

'Tells whether decimal digits without leading zeros are at most a limit, by comparing them as text.
Public Function DecimalAtMost(ByVal Digits As String, ByVal Limit As String) As Boolean
  If (Len(Digits) <> Len(Limit)) Then
    DecimalAtMost = (Len(Digits) < Len(Limit))
  Else
    DecimalAtMost = (StrComp(Digits, Limit, vbBinaryCompare) <= 0)
  End If
End Function

'Returns digits without leading zeros ("0" stays).
Private Function WithoutLeadingZeros(ByVal Digits As String) As String
  Dim Start As Long

  Start = 1
  Do While ((Start < Len(Digits)) And (Mid$(Digits, Start, 1) = "0"))
    Start = (Start + 1)
  Loop
  WithoutLeadingZeros = Mid$(Digits, Start)
End Function

'Returns hex or octal digits (at most 22) as decimal text.
Private Function DigitsToDecimal(ByVal Digits As String, ByVal Base As Long) As String
  Dim Index As Long
  Dim Result As String

  Result = "0"
  For Index = 1 To Len(Digits)
    Result = DecimalMultiplyAdd(Result, Base, DigitValue(Mid$(Digits, Index, 1)))
  Next Index
  DigitsToDecimal = Result
End Function

'Returns the value of one hex or octal digit.
Private Function DigitValue(ByVal Digit As String) As Long
  Dim Code As Long

  Code = AscW(Digit)
  Select Case Code
    Case 48& To 57&
      DigitValue = (Code - 48&)
    Case 65& To 70&
      DigitValue = (Code - 55&)
    Case 97& To 102&
      DigitValue = (Code - 87&)
  End Select
End Function

'Returns Digits * Factor + Addend as decimal text (Factor and Addend small).
Private Function DecimalMultiplyAdd(ByVal Digits As String, ByVal Factor As Long, ByVal Addend As Long) As String
  Dim Index As Long
  Dim Carry As Long
  Dim Product As Long
  Dim Result As String

  Carry = Addend
  For Index = Len(Digits) To 1 Step -1
    Product = (((AscW(Mid$(Digits, Index, 1)) - 48&) * Factor) + Carry)
    Result = ChrW$(48& + (Product Mod 10&)) & Result
    Carry = (Product \ 10&)
  Next Index
  Do While (Carry > 0)
    Result = ChrW$(48& + (Carry Mod 10&)) & Result
    Carry = (Carry \ 10&)
  Loop
  DecimalMultiplyAdd = WithoutLeadingZeros(Result)
End Function

'Returns Big - Small as decimal text; Big is at least Small.
Private Function DecimalSubtract(ByVal Big As String, ByVal Small As String) As String
  Dim Index As Long
  Dim Borrow As Long
  Dim Digit As Long
  Dim Result As String

  Small = String$((Len(Big) - Len(Small)), "0") & Small
  For Index = Len(Big) To 1 Step -1
    Digit = (((AscW(Mid$(Big, Index, 1)) - AscW(Mid$(Small, Index, 1))) - Borrow))
    If (Digit < 0) Then
      Digit = (Digit + 10&)
      Borrow = 1
    Else
      Borrow = 0
    End If
    Result = ChrW$(48& + Digit) & Result
  Next Index
  DecimalSubtract = WithoutLeadingZeros(Result)
End Function

'Returns 2 to the power of 16, 32 or 64 as decimal text.
Private Function PowerOfBits(ByVal Bits As Long) As String
  Select Case Bits
    Case 16
      PowerOfBits = TWO_TO_16
    Case 32
      PowerOfBits = TWO_TO_32
    Case Else
      PowerOfBits = TWO_TO_64
  End Select
End Function

'Returns the largest value of 16, 32 or 64 bits without a sign, as decimal text.
Private Function LargestOfBits(ByVal Bits As Long) As String
  Select Case Bits
    Case 16
      LargestOfBits = LARGEST_16_BITS
    Case 32
      LargestOfBits = LARGEST_32_BITS
    Case Else
      LargestOfBits = LARGEST_64_BITS
  End Select
End Function

'Returns the type of 16, 32 or 64 bits.
Private Function TypeOfBits(ByVal Bits As Long) As Long
  Select Case Bits
    Case 16
      TypeOfBits = TYPE_INTEGER
    Case 32
      TypeOfBits = TYPE_LONG
    Case Else
      TypeOfBits = TYPE_LONGLONG
  End Select
End Function

'Returns the message for a hex or octal number beyond 64 bits.
Private Function TooLarge(ByVal Text As String) As String
  TooLarge = "The number " & ShortNumber(Text) & " is too large: hex and octal numbers can have at most 64 bits (16 hex digits)."
End Function

'Returns the message for a number too large for its type character.
Private Function TooLargeForSuffix(ByVal Text As String, ByVal Suffix As Long) As String
  TooLargeForSuffix = "The number " & ShortNumber(Text) & " is too large for its type character, which makes it " & TypeTitle(Suffix, True) & _
    " (" & TypeSmallest(Suffix) & " to " & TypeLargest(Suffix) & ")."
End Function

'Returns a number's text cut to 30 characters with ... after it.
Private Function ShortNumber(ByVal Text As String) As String
  If (Len(Text) > 30) Then
    ShortNumber = Left$(Text, 30) & "..."
  Else
    ShortNumber = Text
  End If
End Function
