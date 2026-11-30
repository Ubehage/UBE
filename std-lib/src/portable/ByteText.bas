UBE SOURCE 1 MODULE
Attribute UBE_Name = "ByteText"
' Formats exact scalar values into caller-owned counted ASCII bytes.

' A LongLong has at most this many decimal digits. The digit buffers below are sized from it:
' one byte per digit plus one for the sign, and one power of ten per digit.
Private Const LongLongDecimalDigits As Long = 19

' Lengths of the Boolean words True and False.
Private Const TrueLength As Long = 4
Private Const FalseLength As Long = 5

' Appends invariant Boolean text with the same counted-buffer publication contract.
Public Function TryAppendBoolean(ByRef Destination() As Byte, ByRef Used As Long, ByVal Value As Boolean) As Boolean
    Dim Scratch(0 To 4) As Byte
    Dim Count As Long = FalseLength
    Dim Capacity As Long
    Dim Endpoint As Byte
    On Error GoTo Failed
    If Used < 0 Then TryAppendBoolean = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    Capacity = BufferPrimitives.ByteStorageLength(Destination)
    If Used > Capacity Then TryAppendBoolean = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Capacity > 0 Then
        Endpoint = Destination(0)
        Endpoint = Destination(Capacity - 1)
    End If
    If Value Then
        Scratch(0) = CharacterCodes.UpperT
        Scratch(1) = CharacterCodes.LowerR
        Scratch(2) = CharacterCodes.LowerU
        Scratch(3) = CharacterCodes.LowerE
        Count = TrueLength
    Else
        Scratch(0) = CharacterCodes.UpperF
        Scratch(1) = CharacterCodes.LowerA
        Scratch(2) = CharacterCodes.LowerL
        Scratch(3) = CharacterCodes.LowerS
        Scratch(4) = CharacterCodes.LowerE
    End If
    If Count > Capacity - Used Then TryAppendBoolean = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Not BufferPrimitives.CopyByteRange(Scratch, 0, Destination, Used, Count) Then Exit Function
    Used = Used + Count
    TryAppendBoolean = True
    Exit Function
Failed:
    TryAppendBoolean = False
End Function

' Appends signed decimal text atomically, including the minimum LongLong value.
Public Function TryAppendInteger(ByRef Destination() As Byte, ByRef Used As Long, ByVal Value As LongLong) As Boolean
    Dim Scratch(0 To 19) As Byte
    Dim Powers(0 To 18) As LongLong
    Dim Capacity As Long
    Dim Count As Long
    Dim Index As Long
    Dim Digit As Long
    Dim Endpoint As Byte
    Dim Remaining As LongLong
    Dim Twice As LongLong
    Dim Four As LongLong
    Dim Eight As LongLong
    Dim Power As LongLong
    Dim Started As Boolean
    On Error GoTo RuntimeFailure
    If Used < 0 Then TryAppendInteger = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    Capacity = BufferPrimitives.ByteStorageLength(Destination)
    If Used > Capacity Then TryAppendInteger = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Capacity > 0 Then
        Endpoint = Destination(0)
        Endpoint = Destination(Capacity - 1)
    End If
    Remaining = Value
    If Value < 0 Then Scratch(0) = CharacterCodes.MinusSign: Count = 1
    If Value > 0 Then Remaining = -Value
    Power = -1
    Powers(0) = Power
    Index = 1
    Do While Index < LongLongDecimalDigits
        Twice = Power + Power
        Four = Twice + Twice
        Eight = Four + Four
        Power = Eight + Twice
        Powers(Index) = Power
        Index = Index + 1
    Loop
    Index = LongLongDecimalDigits - 1
    Do While Index >= 0
        Power = Powers(Index)
        Digit = 0
        Do While Remaining <= Power
            Remaining = Remaining - Power
            Digit = Digit + 1
        Loop
        If Digit <> 0 Or Started Or Index = 0 Then
            Scratch(Count) = Digit + CharacterCodes.Digit0
            Count = Count + 1
            Started = True
        End If
        Index = Index - 1
    Loop
    If Count > Capacity - Used Then TryAppendInteger = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If BufferPrimitives.CopyByteRange(Scratch, 0, Destination, Used, Count) = False Then TryAppendInteger = False: Exit Function
    Used = Used + Count
    TryAppendInteger = True
    Exit Function
RuntimeFailure:
    TryAppendInteger = False
End Function
