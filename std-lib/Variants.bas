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
