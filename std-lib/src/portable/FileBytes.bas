UBE SOURCE 1 MODULE
Attribute UBE_Name = "FileBytes"
' Implements bounded file progress and publication policy in ordinary UBE source.

' The largest file these routines read, in bytes (one mebibyte).
Private Const MaximumFileBytes As Long = 1048576

' One read or write request moves at most this many bytes.
Private Const TransferChunkBytes As Long = 65536

Private Intrinsic Function StopRequested() As Boolean
Attribute StopRequested.UBE_Primitive = "Thread.StopRequested"
End Function

' Opt-in cooperative reads report observation separately from I/O failure and preserve Err.
Private Function ContinueRead(ByVal Cancellable As Boolean, ByRef WasCancelled As Boolean) As Boolean
    If Cancellable Then
        If StopRequested() Then WasCancelled = True: Exit Function
    End If
    ContinueRead = True
End Function

' Reads an exact bounded size and probes EOF into private caller scratch; never closes the owner.
Private Function TryReadBuffer(ByVal Token As Long, ByVal Length As Long, ByRef Buffer() As Byte, ByRef Failure As Long, ByVal Cancellable As Boolean, ByRef WasCancelled As Boolean) As Boolean
    Dim Probe(0 To 0) As Byte
    Dim Status As Boolean
    Dim Offset As Long
    Dim Progress As Long
    Dim Request As Long
    On Error GoTo RuntimeFailure
    Failure = FileFailures.Success
    WasCancelled = False
    If Length < 0 Or Length > MaximumFileBytes Then
        Failure = FileFailures.InvalidRequest
        TryReadBuffer = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall)
        Exit Function
    End If
    If Not ContinueRead(Cancellable, WasCancelled) Then Exit Function
    Status = BufferPrimitives.TryResizeBytes(Buffer, Length, False)
    If Status = False Then Failure = FileFailures.AllocationFailed: Exit Function
ReadNext:
    If Not ContinueRead(Cancellable, WasCancelled) Then Exit Function
    If Offset = Length Then GoTo ProbeEnd
    Request = Length - Offset
    If Request > TransferChunkBytes Then Request = TransferChunkBytes
    Status = FilePrimitives.TryRead(Token, Buffer, Offset, Request, Progress, Failure)
    If Status = False Then Exit Function
    If Progress <= 0 Or Progress > Request Then Failure = FileFailures.PrematureEnd: TryReadBuffer = FilePrimitives.SetError(ErrorNumbers.DeviceIOError): Exit Function
    Offset = Offset + Progress
    GoTo ReadNext
ProbeEnd:
    If Not ContinueRead(Cancellable, WasCancelled) Then Exit Function
    Status = FilePrimitives.TryRead(Token, Probe, 0, 1, Progress, Failure)
    If Status = False Then Exit Function
    If Progress <> 0 Then Failure = FileFailures.InputGrew: TryReadBuffer = FilePrimitives.SetError(ErrorNumbers.DeviceIOError): Exit Function
    TryReadBuffer = True
    Exit Function
RuntimeFailure:
    Failure = FileFailures.InvalidRequest
    Exit Function
End Function

' Reads from an already-open owner and atomically publishes bytes; the caller retains the owner and its position.
Public Function TryReadOpenBytes(ByVal Token As Long, ByVal Length As Long, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Buffer() As Byte
    Dim WasCancelled As Boolean
    On Error GoTo RuntimeFailure
    If TryReadBuffer(Token, Length, Buffer, Failure, False, WasCancelled) = False Then Exit Function
    If BufferPrimitives.TryCopyBytes(Result, Buffer) = False Then Failure = FileFailures.AllocationFailed: Exit Function
    TryReadOpenBytes = True
    Exit Function
RuntimeFailure:
    Failure = FileFailures.InvalidRequest
    Exit Function
End Function

' Same owner/atomic-output contract; cancellation is checked between bounded read transfers.
' A blocked OS read is not interrupted. The caller still owns Token and closes/retries it.
Public Function TryReadOpenBytesCancellable(ByVal Token As Long, ByVal Length As Long, ByRef Result() As Byte, ByRef Failure As Long, ByRef WasCancelled As Boolean) As Boolean
    Dim Buffer() As Byte
    On Error GoTo RuntimeFailure
    WasCancelled = False
    If Not TryReadBuffer(Token, Length, Buffer, Failure, True, WasCancelled) Then Exit Function
    If Not ContinueRead(True, WasCancelled) Then Exit Function
    If Not BufferPrimitives.TryCopyBytes(Result, Buffer) Then Failure = FileFailures.AllocationFailed: Exit Function
    TryReadOpenBytesCancellable = True
    Exit Function
RuntimeFailure:
    Failure = FileFailures.InvalidRequest
End Function

' Attempts one explicit close while preserving any primary failure and retaining unsuccessful ownership.
Public Function TryClosePreservingError(ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim PrimaryError As Long
    Dim CloseFailure As Long
    Dim Status As Boolean
    PrimaryError = Err.Number
    Status = FilePrimitives.TryClose(Token, CloseFailure)
    If Failure <> FileFailures.Success Then
        TryClosePreservingError = Status
        Status = FilePrimitives.SetError(PrimaryError)
        Exit Function
    End If
    If Status = False Then Failure = CloseFailure
    TryClosePreservingError = Status
End Function

' Reads at most one MiB through bounded transfers, closes before publication, and retains failed-close ownership.
Public Function TryReadAllBytes(ByRef PathUtf8() As Byte, ByVal MaximumBytes As Long, ByRef Result() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Buffer() As Byte
    Dim Status As Boolean
    Dim Length As Long
    Dim EffectiveMaximum As Long
    Dim WasCancelled As Boolean
    EffectiveMaximum = MaximumBytes
    If EffectiveMaximum > MaximumFileBytes Then EffectiveMaximum = MaximumFileBytes
    Status = FilePrimitives.TryOpen(PathUtf8, EffectiveMaximum, Token, Length, Failure)
    If Status = False Then TryReadAllBytes = False: Exit Function
    Status = TryReadBuffer(Token, Length, Buffer, Failure, False, WasCancelled)
    If Token <> 0 Then
        Status = TryClosePreservingError(Token, Failure)
        If Status = False Then GoTo Failed
    End If
    If Failure <> FileFailures.Success Then GoTo Failed
    Status = BufferPrimitives.TryCopyBytes(Result, Buffer)
    If Status = False Then Failure = FileFailures.AllocationFailed: GoTo Failed
    TryReadAllBytes = True
    Exit Function
Failed:
    TryReadAllBytes = False
    Exit Function
End Function

' Writes a validated logical span through bounded requests without flushing or releasing its owner.
Public Function TryWriteByteRange(ByVal Token As Long, ByRef Source() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef Failure As Long) As Boolean
    Dim Status As Boolean
    Dim Length As Long
    Dim Offset As Long
    Dim Progress As Long
    Dim Request As Long
    On Error GoTo RuntimeFailure
    Length = BufferPrimitives.ByteStorageLength(Source)
    Failure = FileFailures.Success
    If Start < 0 Or Count < 0 Or Start > Length Then GoTo InvalidRequest
    If Count > Length - Start Then GoTo InvalidRequest
    If Count = 0 Then
        TryWriteByteRange = FilePrimitives.TryWrite(Token, Source, Start, 0, Progress, Failure)
        Exit Function
    End If
WriteNext:
    If Offset = Count Then TryWriteByteRange = True: Exit Function
    Request = Count - Offset
    If Request > TransferChunkBytes Then Request = TransferChunkBytes
    Status = FilePrimitives.TryWrite(Token, Source, Start + Offset, Request, Progress, Failure)
    If Status = False Then TryWriteByteRange = False: Exit Function
    If Progress <= 0 Or Progress > Request Then Failure = FileFailures.WriteFailed: TryWriteByteRange = FilePrimitives.SetError(ErrorNumbers.DeviceIOError): Exit Function
    Offset = Offset + Progress
    GoTo WriteNext
InvalidRequest:
    Failure = FileFailures.InvalidRequest
    TryWriteByteRange = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall)
    Exit Function
RuntimeFailure:
    Failure = FileFailures.InvalidRequest
    TryWriteByteRange = False
End Function

' Writes the complete counted array and flushes only after every byte succeeds.
Public Function TryWriteAllBytes(ByVal Token As Long, ByRef Source() As Byte, ByRef Failure As Long) As Boolean
    Dim Length As Long
    On Error GoTo RuntimeFailure
    Length = BufferPrimitives.ByteStorageLength(Source)
    If TryWriteByteRange(Token, Source, 0, Length, Failure) = False Then TryWriteAllBytes = False: Exit Function
    TryWriteAllBytes = FilePrimitives.TryFlush(Token, Failure)
    Exit Function
RuntimeFailure:
    Failure = FileFailures.InvalidRequest
    TryWriteAllBytes = False
End Function
