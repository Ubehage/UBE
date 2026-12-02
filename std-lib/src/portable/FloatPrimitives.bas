Attribute VB_Name = "FloatPrimitives"
' The bits of a floating-point number, for code that stores numbers as bytes.

' Gives the IEEE bits of Value: all 64 when BitWidth is 64, and when it is 32 the 32 bits of the
' nearest Single, in the low half of Bits.
Public Intrinsic Function TryToBits(ByVal Value As Double, ByVal BitWidth As Long, ByRef Bits As LongLong) As Boolean
Attribute TryToBits.UBE_Primitive = "Float.TryToBits"
End Function

' Gives the number that IEEE bits stand for: the 64 bits of a Double when BitWidth is 64, and the
' low 32 bits as a Single when it is 32.
Public Intrinsic Function TryFromBits(ByVal Bits As LongLong, ByVal BitWidth As Long, ByRef Value As Double) As Boolean
Attribute TryFromBits.UBE_Primitive = "Float.TryFromBits"
End Function
