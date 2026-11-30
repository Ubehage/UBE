UBE SOURCE 1 MODULE
Attribute UBE_Name = "StandardStreams"
' Completes counted standard-stream writes through bounded progress operations.

' Values of the Stream argument.
Public Const StandardOutput As Long = 1
Public Const StandardError As Long = 2

' One write request moves at most this many bytes.
Private Const TransferChunkBytes As Long = 65536

' Writes a validated byte span to stdout or stderr, refusing stalled or impossible progress.
Public Function TryWriteBytes(ByVal Stream As Long, ByRef Source() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef Failure As Long) As Boolean
    Dim Length As Long
    Dim Offset As Long
    Dim Request As Long
    Dim Written As Long
    On Error GoTo Failed
    Failure = FileFailures.Success
    Length = BufferPrimitives.ByteStorageLength(Source)
    If Stream <> StandardOutput And Stream <> StandardError Then GoTo InvalidRequest
    If Start < 0 Or Count < 0 Or Start > Length Then GoTo InvalidRequest
    If Count > Length - Start Then GoTo InvalidRequest
    If Count = 0 Then
        TryWriteBytes = SystemPrimitives.TryWriteStandard(Stream, Source, Start, 0, Written, Failure)
        Exit Function
    End If
    Do While Offset < Count
        Request = Count - Offset
        If Request > TransferChunkBytes Then Request = TransferChunkBytes
        If Not SystemPrimitives.TryWriteStandard(Stream, Source, Start + Offset, Request, Written, Failure) Then Exit Function
        If Written <= 0 Or Written > Request Then
            Failure = FileFailures.WriteFailed
            TryWriteBytes = FilePrimitives.SetError(ErrorNumbers.DeviceIOError)
            Exit Function
        End If
        Offset = Offset + Written
    Loop
    TryWriteBytes = True
    Exit Function
InvalidRequest:
    Failure = FileFailures.InvalidRequest
    TryWriteBytes = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall)
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
    TryWriteBytes = False
End Function
