Attribute VB_Name = "VariantValues"
' Reflection is ordinary UBE; storage inspection is the sole intrinsic boundary.
Public Function IsEmpty(ByVal Value As Variant) As Boolean
    IsEmpty = VariantPrimitives.GetTag(Value) = 0
End Function

Public Function IsNull(ByVal Value As Variant) As Boolean
    IsNull = VariantPrimitives.GetTag(Value) = 1
End Function

' Tells whether the argument of an Optional parameter that is a Variant was left out. The parameter
' then holds an error value (kind 10), and nothing else makes one yet.
Public Function IsMissing(ByVal Value As Variant) As Boolean
    IsMissing = VariantPrimitives.GetTag(Value) = 10
End Function

Public Function VarType(ByVal Value As Variant) As Long
    VarType = VariantPrimitives.GetTag(Value)
End Function
