Attribute VB_Name = "Memory"
' Requests a full collection and returns whether storage was released.
Public Intrinsic Function CollectGarbage() As Boolean
Attribute CollectGarbage.UBE_Primitive = "Memory.Collect"
End Function
