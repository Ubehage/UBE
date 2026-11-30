UBE SOURCE 1 MODULE
Attribute UBE_Name = "WindowsImages"
' Checks bounded Windows executable framing using counted reads and explicit file ownership.

' Reported through the Failure argument when the file is not an AMD64 executable.
' Every other value comes from FileFailures.
Private Const InvalidImageFailure As Long = 16

' The file is read in pieces of at most this many bytes.
Private Const ReadChunkBytes As Long = 65536

' The MS-DOS header that opens every executable: its length, and where its
' four-byte field holding the position of the PE header starts.
Private Const DosHeaderLength As Long = 64
Private Const PeHeaderPositionOffset As Long = 60

' The part of the PE header that is checked: the four-byte signature, the
' 20-byte file header, and the two-byte magic number of the optional header.
' The offsets below count from the start of the signature.
Private Const PeHeaderCheckedLength As Long = 26
Private Const MachineOffset As Long = 4
Private Const CharacteristicsOffset As Long = 22
Private Const OptionalMagicOffset As Long = 24

' The smallest file that can hold both headers.
Private Const MinimumImageBytes As Long = 90

' Machine type AMD64 (hexadecimal 8664), low byte first.
Private Const MachineAMD64LowByte As Long = 100
Private Const MachineAMD64HighByte As Long = 134

' Optional-header magic number of a 64-bit image (hexadecimal 020B), low byte first.
Private Const Magic64BitLowByte As Long = 11
Private Const Magic64BitHighByte As Long = 2

' Characteristics flags: "executable image" in the low byte, "DLL" in the high byte.
Private Const ExecutableImageFlag As Long = 2
Private Const DllFlagInHighByte As Long = 32

Private Const BitsPerByte As Long = 8

' Reads a complete requested span; a successful zero-length transfer cannot stall this loop.
Private Function ReadExact(ByVal Token As Long, ByRef Bytes() As Byte, ByVal Count As Long, ByRef Failure As Long) As Boolean
    Dim Offset As Long
    Dim Progress As Long
    On Error GoTo Failed
    Do While Offset < Count
        If Not FilePrimitives.TryRead(Token, Bytes, Offset, Count - Offset, Progress, Failure) Then Exit Function
        If Progress <= 0 Or Progress > Count - Offset Then
            Failure = FileFailures.PrematureEnd
            ReadExact = FilePrimitives.SetError(ErrorNumbers.DeviceIOError)
            Exit Function
        End If
        Offset = Offset + Progress
    Loop
    ReadExact = True
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Tests one byte flag without requiring integral bitwise operators in the bootstrap subset.
Private Function HasFlag(ByVal Value As Long, ByVal Flag As Long) As Boolean
    Dim Pair As Long
    Pair = Flag + Flag
    Do While Value >= Pair
        Value = Value - Pair
    Loop
    HasFlag = Value >= Flag
End Function

' Accepts a bounded AMD64 PE32+ executable header, closes its owner, and retains failed-close tokens.
Public Function TryCheckAMD64Executable(ByRef PathUtf8() As Byte, ByVal MaximumBytes As Long, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Bytes() As Byte
    Dim Length As Long
    Dim Offset As LongLong
    Dim Index As Long
    Dim Shift As Long
    Dim Position As Long
    Dim Request As Long
    Dim CloseFailure As Long
    Dim PrimaryError As Long
    Dim Status As Boolean
    On Error GoTo Failed
    If Token <> 0 Then Failure = FileFailures.InvalidRequest: TryCheckAMD64Executable = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If MaximumBytes < MinimumImageBytes Then Failure = FileFailures.InvalidRequest: TryCheckAMD64Executable = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Not FilePrimitives.TryOpen(PathUtf8, MaximumBytes, Token, Length, Failure) Then Exit Function
    If Length < MinimumImageBytes Then GoTo InvalidImage
    If Not BufferPrimitives.TryResizeBytes(Bytes, ReadChunkBytes, False) Then Failure = FileFailures.AllocationFailed: GoTo Cleanup
    If Not ReadExact(Token, Bytes, DosHeaderLength, Failure) Then GoTo Cleanup
    If Bytes(0) <> CharacterCodes.UpperM Or Bytes(1) <> CharacterCodes.UpperZ Then GoTo InvalidImage
    Index = DosHeaderLength - 1
    Do While Index >= PeHeaderPositionOffset
        Shift = 0
        Do While Shift < BitsPerByte
            Offset = Offset + Offset
            Shift = Shift + 1
        Loop
        Offset = Offset + Bytes(Index)
        Index = Index - 1
    Loop
    If Offset < DosHeaderLength Or Offset > Length - PeHeaderCheckedLength Then GoTo InvalidImage
    Position = DosHeaderLength
    Do While Position < Offset
        If Offset - Position > ReadChunkBytes Then
            Request = ReadChunkBytes
        Else
            Request = Offset - Position
        End If
        If Not ReadExact(Token, Bytes, Request, Failure) Then GoTo Cleanup
        Position = Position + Request
    Loop
    If Not ReadExact(Token, Bytes, PeHeaderCheckedLength, Failure) Then GoTo Cleanup
    If Bytes(0) <> CharacterCodes.UpperP Or Bytes(1) <> CharacterCodes.UpperE Or Bytes(2) <> 0 Or Bytes(3) <> 0 Then GoTo InvalidImage
    If Bytes(MachineOffset) <> MachineAMD64LowByte Or Bytes(MachineOffset + 1) <> MachineAMD64HighByte Then GoTo InvalidImage
    If Bytes(OptionalMagicOffset) <> Magic64BitLowByte Or Bytes(OptionalMagicOffset + 1) <> Magic64BitHighByte Then GoTo InvalidImage
    If Not HasFlag(Bytes(CharacteristicsOffset), ExecutableImageFlag) Then GoTo InvalidImage
    If HasFlag(Bytes(CharacteristicsOffset + 1), DllFlagInHighByte) Then GoTo InvalidImage
    Status = True
    GoTo Cleanup
InvalidImage:
    Failure = InvalidImageFailure
    Status = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall)
Cleanup:
    PrimaryError = Err.Number
    If Not FilePrimitives.TryClose(Token, CloseFailure) Then
        If Failure = FileFailures.Success Then Failure = CloseFailure: Exit Function
    End If
    If Failure <> FileFailures.Success Then
        Status = FilePrimitives.SetError(PrimaryError)
        Exit Function
    End If
    TryCheckAMD64Executable = Status
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
    Status = False
    GoTo Cleanup
End Function
