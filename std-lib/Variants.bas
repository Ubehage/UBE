Attribute VB_Name = "Variants"
'VB6's Variant, as UBE library code (owner, 2026-12-11: "Keep Variants fully as in VB6."). A Variant is the
'record VariantData below, which programs cannot name: Dim V As Variant (or a Dim without a type) is one. The
'compiler stores a value into it itself (its kind, number and text); the functions here read it. What VB6 does
'was measured with VB6 (2026-12-11).
Option Explicit

'A Variant: 24 bytes, the size of Windows' VARIANT. Kind is its VarType (vbEmpty 0, vbNull 1, vbInteger 2,
'vbLong 3, vbSingle 4, vbDouble 5, vbCurrency 6, vbDate 7, vbString 8, vbBoolean 11, vbByte 17, vbLongLong 20);
'Number holds a whole number, a Boolean (-1 or 0), a Currency's 1/10000ths, or a Single's, Double's or Date's
'bits as a Double; Text holds a String's characters (else it is empty). The compiler writes these places
'directly (modEmit: EmitVariantStore), so their order and types must stay as they are.
Private Type VariantData
  Kind As Integer
  Number As LongLong
  Text As String
End Type

'Returns what a Variant holds, as a number (VB6: VarType): vbEmpty, vbNull, vbInteger and so on.
Public Function VarType(Value As Variant) As Integer
  VarType = Value.Kind
End Function

'Returns the name of what a Variant holds (VB6: TypeName): "Empty", "Null", "Integer", "Long", "Single",
'"Double", "Currency", "Date", "String", "Boolean", "Byte" or "LongLong".
Public Function TypeName(Value As Variant) As String
  Select Case Value.Kind
    Case 0
      TypeName = "Empty"
    Case 1
      TypeName = "Null"
    Case 2
      TypeName = "Integer"
    Case 3
      TypeName = "Long"
    Case 4
      TypeName = "Single"
    Case 5
      TypeName = "Double"
    Case 6
      TypeName = "Currency"
    Case 7
      TypeName = "Date"
    Case 8
      TypeName = "String"
    Case 11
      TypeName = "Boolean"
    Case 17
      TypeName = "Byte"
    Case 20
      TypeName = "LongLong"
    Case Else
      TypeName = "Unknown"
  End Select
End Function

'Tells whether a Variant is Empty: never given a value, or given Empty (VB6: IsEmpty).
Public Function IsEmpty(Value As Variant) As Boolean
  IsEmpty = (Value.Kind = 0)
End Function

'Tells whether a Variant is Null (VB6: IsNull).
Public Function IsNull(Value As Variant) As Boolean
  IsNull = (Value.Kind = 1)
End Function

'The routines below read a Variant's value as a typed value; the compiler calls them where a program reads
'one (modEmit: EmitVariantRead). They convert as a store into that type does (a String is read as a number,
'a number becomes text); Empty is 0, "" or False; Null is error 94 (VB6: Invalid use of Null). An error
'leaves the routine (Err.Raise), so the program's statement that read the Variant fails as in VB6.

'Returns a Variant's Single, Double or Date bits as a Double.
Private Function VariantBits(Value As Variant) As Double
  Dim D As Double

  PokeLongLong VarPtr(D), Value.Number
  VariantBits = D
End Function

'Returns a Variant's Currency (its 1/10000ths in Number).
Private Function VariantCurrencyBits(Value As Variant) As Currency
  Dim C As Currency

  PokeLongLong VarPtr(C), Value.Number
  VariantCurrencyBits = C
End Function

'Returns a Variant's value as a whole number (for a Byte, Integer, Long or LongLong; the store narrows it).
Private Function VariantToWhole(Value As Variant) As LongLong
  On Error GoTo Failed
  Select Case Value.Kind
    Case 0
      VariantToWhole = 0
    Case 1
      Err.Raise 94
    Case 2, 3, 11, 17, 20
      VariantToWhole = Value.Number
    Case 4, 5, 7
      VariantToWhole = VariantBits(Value)
    Case 6
      VariantToWhole = VariantCurrencyBits(Value)
    Case 8
      VariantToWhole = Value.Text
    Case Else
      Err.Raise 13
  End Select
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Returns a Variant's value as a Boolean.
Private Function VariantToBoolean(Value As Variant) As Boolean
  On Error GoTo Failed
  Select Case Value.Kind
    Case 0
      VariantToBoolean = False
    Case 1
      Err.Raise 94
    Case 2, 3, 11, 17, 20
      VariantToBoolean = (Value.Number <> 0)
    Case 4, 5, 7
      VariantToBoolean = (VariantBits(Value) <> 0)
    Case 6
      VariantToBoolean = (Value.Number <> 0)
    Case 8
      VariantToBoolean = Value.Text
    Case Else
      Err.Raise 13
  End Select
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Tells whether a Variant used as a condition (If, Do While and the like) is True: Null counts as False, as
'in VB6.
Private Function VariantIsTrue(Value As Variant) As Boolean
  On Error GoTo Failed
  If (Value.Kind = 1) Then Exit Function
  VariantIsTrue = VariantToBoolean(Value)
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Returns a Variant's value as a Double.
Private Function VariantToDouble(Value As Variant) As Double
  On Error GoTo Failed
  Select Case Value.Kind
    Case 0
      VariantToDouble = 0
    Case 1
      Err.Raise 94
    Case 2, 3, 11, 17, 20
      VariantToDouble = Value.Number
    Case 4, 5, 7
      VariantToDouble = VariantBits(Value)
    Case 6
      VariantToDouble = VariantCurrencyBits(Value)
    Case 8
      VariantToDouble = Value.Text
    Case Else
      Err.Raise 13
  End Select
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Returns a Variant's value as a Single.
Private Function VariantToSingle(Value As Variant) As Single
  Dim S As Single

  On Error GoTo Failed
  If (Value.Kind = 8) Then
    S = Value.Text
  Else
    S = VariantToDouble(Value)
  End If
  VariantToSingle = S
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Returns a Variant's value as a Currency.
Private Function VariantToCurrency(Value As Variant) As Currency
  On Error GoTo Failed
  Select Case Value.Kind
    Case 0
      VariantToCurrency = 0
    Case 1
      Err.Raise 94
    Case 2, 3, 11, 17, 20
      VariantToCurrency = Value.Number
    Case 4, 5, 7
      VariantToCurrency = VariantBits(Value)
    Case 6
      VariantToCurrency = VariantCurrencyBits(Value)
    Case 8
      VariantToCurrency = Value.Text
    Case Else
      Err.Raise 13
  End Select
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Returns a Variant's value as a Date.
Private Function VariantToDate(Value As Variant) As Date
  Dim T As Date

  On Error GoTo Failed
  Select Case Value.Kind
    Case 1
      Err.Raise 94
    Case 7
      PokeLongLong VarPtr(T), Value.Number
    Case 8
      T = Value.Text
    Case Else
      T = VariantToDouble(Value)
  End Select
  VariantToDate = T
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Returns a Variant's value as a String.
Private Function VariantToString(Value As Variant) As String
  Dim S As Single
  Dim T As Date

  On Error GoTo Failed
  Select Case Value.Kind
    Case 0
      VariantToString = ""
    Case 1
      Err.Raise 94
    Case 2, 3, 17, 20
      VariantToString = Value.Number
    Case 11
      VariantToString = (Value.Number <> 0)
    Case 4
      S = VariantBits(Value)
      VariantToString = S
    Case 5
      VariantToString = VariantBits(Value)
    Case 6
      VariantToString = VariantCurrencyBits(Value)
    Case 7
      PokeLongLong VarPtr(T), Value.Number
      VariantToString = T
    Case 8
      VariantToString = Value.Text
    Case Else
      Err.Raise 13
  End Select
  Exit Function
Failed:
  Err.Raise Err.Number
End Function

'Returns a Variant's value as text for &: as VariantToString, but Null gives "" (VB6: Null & "x" is "x").
Private Function VariantToText(Value As Variant) As String
  On Error GoTo Failed
  If (Value.Kind = 1) Then Exit Function
  VariantToText = VariantToString(Value)
  Exit Function
Failed:
  Err.Raise Err.Number
End Function
