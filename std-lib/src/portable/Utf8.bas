UBE SOURCE 1 MODULE
Attribute UBE_Name = "Utf8"
' Validates scalar UTF-8 sequences in zero-based counted byte storage without String allocation.

' Byte values that structure a UTF-8 sequence.
Private Const SingleByteLimit As Long = 128
Private Const ContinuationMarker As Long = 128
Private Const ContinuationLast As Long = 191
Private Const ContinuationValues As Long = 64
Private Const LeadTwoMarker As Long = 192
Private Const LeadTwoFirst As Long = 194
Private Const LeadThreeMarker As Long = 224
Private Const SurrogateLead As Long = 237
Private Const LeadFourMarker As Long = 240
Private Const LeadLast As Long = 244

' Limits on the second byte. They exclude overlong forms, surrogates and values past the last scalar.
Private Const SecondFirstAfterLeadThree As Long = 160
Private Const SecondLastBeforeSurrogates As Long = 159
Private Const SecondFirstAfterLeadFour As Long = 144
Private Const SecondLastAtLeadLast As Long = 143

' Unicode scalar ranges. Surrogates are not scalars.
Private Const ThreeByteFirst As Long = 2048
Private Const FourByteFirst As Long = 65536
Private Const SurrogateFirst As Long = 55296
Private Const SurrogateLast As Long = 57343
Private Const ScalarLast As Long = 1114111

' Returns byte width and UTF-16 width for one scalar; the two output variables must be distinct.
Public Function TrySequenceWidth(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Length As Long, ByRef ByteWidth As Long, ByRef Utf16Width As Long) As Boolean
    Dim First As Long
    Dim Second As Long
    Dim NextByte As Long
    Dim Index As Long
    Dim Actual As Long
    Dim Endpoint As Long
    On Error GoTo InvalidSequence
    ByteWidth = 0
    Utf16Width = 0
    Actual = BufferPrimitives.ByteStorageLength(Bytes)
    If Length < 0 Or Length > Actual Then TrySequenceWidth = False: Exit Function
    If Offset < 0 Or Offset >= Length Then TrySequenceWidth = False: Exit Function
    Endpoint = Bytes(0)
    Endpoint = Bytes(Actual - 1)
    First = Bytes(Offset)
    If First < SingleByteLimit Then ByteWidth = 1: Utf16Width = 1: TrySequenceWidth = True: Exit Function
    If First < LeadTwoFirst Or First > LeadLast Then TrySequenceWidth = False: Exit Function
    ByteWidth = 2
    If First >= LeadThreeMarker Then ByteWidth = 3
    If First >= LeadFourMarker Then ByteWidth = 4
    If ByteWidth > Length - Offset Then ByteWidth = 0: TrySequenceWidth = False: Exit Function
    Second = Bytes(Offset + 1)
    If First = LeadThreeMarker And Second < SecondFirstAfterLeadThree Then GoTo InvalidSequence
    If First = SurrogateLead And Second > SecondLastBeforeSurrogates Then GoTo InvalidSequence
    If First = LeadFourMarker And Second < SecondFirstAfterLeadFour Then GoTo InvalidSequence
    If First = LeadLast And Second > SecondLastAtLeadLast Then GoTo InvalidSequence
    Index = 1
    Do While Index < ByteWidth
        NextByte = Bytes(Offset + Index)
        If NextByte < ContinuationMarker Or NextByte > ContinuationLast Then GoTo InvalidSequence
        Index = Index + 1
    Loop
    Utf16Width = 1
    If ByteWidth = 4 Then Utf16Width = 2
    TrySequenceWidth = True
    Exit Function
InvalidSequence:
    ByteWidth = 0
    Utf16Width = 0
    TrySequenceWidth = False
End Function

' Decodes one validated scalar and publishes distinct outputs only after complete success.
Public Function TryDecodeScalar(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Length As Long, ByRef Scalar As Long, ByRef ByteWidth As Long) As Boolean
    Dim SequenceBytes As Long
    Dim Utf16Width As Long
    Dim Value As Long
    Dim Index As Long
    On Error GoTo Failed
    If Not TrySequenceWidth(Bytes, Offset, Length, SequenceBytes, Utf16Width) Then Exit Function
    Value = Bytes(Offset)
    If SequenceBytes = 2 Then Value = Value - LeadTwoMarker
    If SequenceBytes = 3 Then Value = Value - LeadThreeMarker
    If SequenceBytes = 4 Then Value = Value - LeadFourMarker
    Index = 1
    Do While Index < SequenceBytes
        Value = (Value * ContinuationValues) + (Bytes(Offset + Index) - ContinuationMarker)
        Index = Index + 1
    Loop
    Scalar = Value
    ByteWidth = SequenceBytes
    TryDecodeScalar = True
    Exit Function
Failed:
    TryDecodeScalar = False
End Function

' Encodes one Unicode scalar into a validated span without partial destination publication.
Public Function TryEncodeScalar(ByVal Scalar As Long, ByRef Destination() As Byte, ByVal Offset As Long, ByRef ByteWidth As Long) As Boolean
    Dim Scratch(0 To 3) As Byte
    Dim SequenceBytes As Long
    Dim Value As Long
    Dim Index As Long
    Dim Length As Long
    Dim Endpoint As Long
    On Error GoTo Failed
    If Scalar < 0 Or Scalar > ScalarLast Then GoTo InvalidScalar
    If Scalar >= SurrogateFirst And Scalar <= SurrogateLast Then GoTo InvalidScalar
    SequenceBytes = 1
    If Scalar >= SingleByteLimit Then SequenceBytes = 2
    If Scalar >= ThreeByteFirst Then SequenceBytes = 3
    If Scalar >= FourByteFirst Then SequenceBytes = 4
    Length = BufferPrimitives.ByteStorageLength(Destination)
    If Offset < 0 Or Offset > Length Then GoTo InvalidSpan
    If SequenceBytes > Length - Offset Then GoTo InvalidSpan
    Endpoint = Destination(0)
    Endpoint = Destination(Length - 1)
    Value = Scalar
    Index = SequenceBytes - 1
    Do While Index > 0
        Scratch(Index) = ContinuationMarker + (Value Mod ContinuationValues)
        Value = Value \ ContinuationValues
        Index = Index - 1
    Loop
    If SequenceBytes = 2 Then Value = Value + LeadTwoMarker
    If SequenceBytes = 3 Then Value = Value + LeadThreeMarker
    If SequenceBytes = 4 Then Value = Value + LeadFourMarker
    Scratch(0) = Value
    If Not BufferPrimitives.CopyByteRange(Scratch, 0, Destination, Offset, SequenceBytes) Then Exit Function
    ByteWidth = SequenceBytes
    TryEncodeScalar = True
    Exit Function
InvalidScalar:
    TryEncodeScalar = False
    Exit Function
InvalidSpan:
    TryEncodeScalar = False
    Exit Function
Failed:
    TryEncodeScalar = False
End Function
