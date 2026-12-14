Attribute VB_Name = "modTypes"
'The types UBE knows so far: their names, sizes and ranges.
Option Explicit

Public Const TYPE_NONE As Long = 0
Public Const TYPE_BYTE As Long = 1
Public Const TYPE_INTEGER As Long = 2
Public Const TYPE_LONG As Long = 3
Public Const TYPE_LONGLONG As Long = 4
Public Const TYPE_BOOLEAN As Long = 5     'True is -1, False is 0; any other value stored becomes True
Public Const TYPE_LONGPTR As Long = 6     'a pointer or handle: 64 bits on 64-bit Windows, the same as LongLong
Public Const TYPE_RECORD As Long = 7      'a user-defined type; the Dim's Record names which
Public Const TYPE_STRING As Long = 8      'a String: the address of its characters (64 bits), 0 when it is empty (std-lib\Strings.bas)
Public Const TYPE_SINGLE As Long = 9      'a 32-bit IEEE floating-point number (VB6's Single)
Public Const TYPE_DOUBLE As Long = 10     'a 64-bit IEEE floating-point number (VB6's Double)
Public Const TYPE_CURRENCY As Long = 11   'VB6's Currency: a whole number of 1/10000ths in 64 bits (-922337203685477.5808 to
                                          '922337203685477.5807); an expression gives it as that whole number (Numeric)
Public Const TYPE_DATE As Long = 12       'VB6's Date: a Double of days since 1899-12-30, the time its fraction (-657434.99... to
                                          '2958465.99..., 100-01-01 to 9999-12-31 23:59:59); stored and worked out as a Double
Public Const TYPE_OBJECT As Long = 13     'a reference to an object of a class: its address (64 bits), 0 for Nothing; the Dim's
                                          'Record names its NODE_CLASS, or is 0 for As Object (any class)
Public Const TYPE_LONG128 As Long = 14    'a whole number of 128 bits (UBE's own); arithmetic with one is done in 128 bits

'Returns the type a type name stands for (TYPE_NONE when UBE does not know it). FoldedName is lower case.
Public Function TypeFromName(ByVal FoldedName As String) As Long
  Select Case FoldedName
    Case "byte"
      TypeFromName = TYPE_BYTE
    Case "integer"
      TypeFromName = TYPE_INTEGER
    Case "long"
      TypeFromName = TYPE_LONG
    Case "longlong"
      TypeFromName = TYPE_LONGLONG
    Case "long128"
      TypeFromName = TYPE_LONG128
    Case "boolean"
      TypeFromName = TYPE_BOOLEAN
    Case "longptr"
      TypeFromName = TYPE_LONGPTR
    Case "string"
      TypeFromName = TYPE_STRING
    Case "single"
      TypeFromName = TYPE_SINGLE
    Case "double"
      TypeFromName = TYPE_DOUBLE
    Case "currency"
      TypeFromName = TYPE_CURRENCY
    Case "date"
      TypeFromName = TYPE_DATE
  End Select
End Function

'Tells whether a name is a type of VB6 or UBE that is not supported yet. FoldedName is lower case.
Public Function IsTypeNotSupportedYet(ByVal FoldedName As String) As Boolean
  Select Case FoldedName
    Case "variant"
      IsTypeNotSupportedYet = True
  End Select
End Function

'Returns the type's name as it is written, with "a" or "an" before it when WithArticle is True.
Public Function TypeTitle(ByVal TypeCode As Long, ByVal WithArticle As Boolean) As String
  Select Case TypeCode
    Case TYPE_BYTE
      TypeTitle = "Byte"
    Case TYPE_INTEGER
      TypeTitle = "Integer"
    Case TYPE_LONG
      TypeTitle = "Long"
    Case TYPE_LONGLONG
      TypeTitle = "LongLong"
    Case TYPE_LONG128
      TypeTitle = "Long128"
    Case TYPE_LONGPTR
      TypeTitle = "LongPtr"
    Case TYPE_BOOLEAN
      TypeTitle = "Boolean"
    Case TYPE_STRING
      TypeTitle = "String"
    Case TYPE_SINGLE
      TypeTitle = "Single"
    Case TYPE_DOUBLE
      TypeTitle = "Double"
    Case TYPE_CURRENCY
      TypeTitle = "Currency"
    Case TYPE_DATE
      TypeTitle = "Date"
    Case TYPE_OBJECT
      TypeTitle = "object"
  End Select
  If WithArticle Then
    If ((TypeCode = TYPE_INTEGER) Or (TypeCode = TYPE_OBJECT)) Then TypeTitle = "an " & TypeTitle Else TypeTitle = "a " & TypeTitle
  End If
End Function

'Returns the type's size in bits (a String's: its address).
Public Function TypeBits(ByVal TypeCode As Long) As Long
  Select Case TypeCode
    Case TYPE_BYTE
      TypeBits = 8
    Case TYPE_INTEGER
      TypeBits = 16
    Case TYPE_LONG
      TypeBits = 32
    Case TYPE_LONGLONG, TYPE_LONGPTR, TYPE_STRING, TYPE_DOUBLE, TYPE_CURRENCY, TYPE_DATE, TYPE_OBJECT
      TypeBits = 64
    Case TYPE_SINGLE
      TypeBits = 32
    Case TYPE_LONG128
      TypeBits = 128
    Case TYPE_BOOLEAN
      TypeBits = 16
  End Select
End Function

'Tells whether the type is a floating-point type (Single or Double, or Date, which is a Double).
Public Function IsFloatType(ByVal TypeCode As Long) As Boolean
  IsFloatType = (((TypeCode = TYPE_SINGLE) Or (TypeCode = TYPE_DOUBLE)) Or (TypeCode = TYPE_DATE))
End Function

'Tells whether the type has negative values (Byte has none).
Public Function TypeIsSigned(ByVal TypeCode As Long) As Boolean
  TypeIsSigned = (TypeCode <> TYPE_BYTE)
End Function

'Returns the type's largest value as decimal text (a Currency's in 1/10000ths, as it is stored).
Public Function TypeLargest(ByVal TypeCode As Long) As String
  Select Case TypeCode
    Case TYPE_BYTE
      TypeLargest = "255"
    Case TYPE_INTEGER
      TypeLargest = "32767"
    Case TYPE_LONG
      TypeLargest = "2147483647"
    Case TYPE_LONGLONG, TYPE_LONGPTR, TYPE_CURRENCY
      TypeLargest = "9223372036854775807"
    Case TYPE_LONG128
      TypeLargest = "170141183460469231731687303715884105727"
    Case TYPE_BOOLEAN
      TypeLargest = "0"
  End Select
End Function

'Returns the size of the type's smallest value as decimal text, without its minus sign.
Public Function TypeSmallestMagnitude(ByVal TypeCode As Long) As String
  Select Case TypeCode
    Case TYPE_BYTE
      TypeSmallestMagnitude = "0"
    Case TYPE_INTEGER
      TypeSmallestMagnitude = "32768"
    Case TYPE_LONG
      TypeSmallestMagnitude = "2147483648"
    Case TYPE_LONGLONG, TYPE_LONGPTR, TYPE_CURRENCY
      TypeSmallestMagnitude = "9223372036854775808"
    Case TYPE_LONG128
      TypeSmallestMagnitude = "170141183460469231731687303715884105728"
    Case TYPE_BOOLEAN
      TypeSmallestMagnitude = "1"
  End Select
End Function

'Returns the type's smallest value as decimal text.
Public Function TypeSmallest(ByVal TypeCode As Long) As String
  If (TypeCode = TYPE_BYTE) Then
    TypeSmallest = "0"
  Else
    TypeSmallest = "-" & TypeSmallestMagnitude(TypeCode)
  End If
End Function

'Tells whether a variable of one type can be passed ByRef as the other: the same type, or LongPtr and
'LongLong, which are the same on 64-bit Windows.
Public Function IsSameStorage(ByVal TypeA As Long, ByVal TypeB As Long) As Boolean
  If (TypeA = TypeB) Then
    IsSameStorage = True
  ElseIf ((TypeA = TYPE_LONGPTR) Or (TypeA = TYPE_LONGLONG)) Then
    IsSameStorage = ((TypeB = TYPE_LONGPTR) Or (TypeB = TYPE_LONGLONG))
  End If
End Function
