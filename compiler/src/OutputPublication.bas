Attribute VB_Name = "OutputPublication"
' Guards adjacent private stages and atomic publication against project input aliases.
Public Const InputIR As Long = 1
Public Const Executable As Long = 2
Public Const ImportDefinition As Long = 3
Public Const ImportLibrary As Long = 4
Public Const ImportLog As Long = 5
Public Const CompilerLog As Long = 6

' Selects a reviewed fixed stage filename without permitting arbitrary cleanup paths.
Private Function StageLeaf(ByVal Kind As Long, ByRef Leaf() As Byte) As Boolean
    Dim Text As Long
    If Kind = InputIR Then Text = CompilerText.StageLeafInputIR
    If Kind = Executable Then Text = CompilerText.StageLeafExecutable
    If Kind = ImportDefinition Then Text = CompilerText.StageLeafImportDefinition
    If Kind = ImportLibrary Then Text = CompilerText.StageLeafImportLibrary
    If Kind = ImportLog Then Text = CompilerText.StageLeafImportLog
    If Kind = CompilerLog Then Text = CompilerText.StageLeafCompilerLog
    If Text = 0 Then Exit Function
    StageLeaf = CompilerText.TryCopy(Text, Leaf)
End Function

' Resolves one of the six reviewed leaves within a stage and preserves Result on failure.
Public Function TryStagePath(ByRef Stage() As Byte, ByVal Kind As Long, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Leaf() As Byte
    On Error GoTo Failed
    Failure = 1
    If Kind < InputIR Or Kind > CompilerLog Then TryStagePath = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    Failure = 3
    If StageLeaf(Kind, Leaf) = False Then Exit Function
    TryStagePath = WindowsPaths.TryResolveSource(Stage, Leaf, Result, Failure)
    Exit Function
Failed:
    Failure = 1
    Exit Function
End Function

' Resolves one bounded emission chunk; ordinal two is reserved for quota-diagnostic replay.
Public Function TryEmissionPath(ByRef Stage() As Byte, ByVal Ordinal As Long, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Leaf() As Byte
    Dim Used As Long
    On Error GoTo Failed
    Failure = 1
    If Ordinal < 0 Or Ordinal > 2 Then TryEmissionPath = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Not BufferPrimitives.TryResizeBytes(Leaf, CompilerText.Length(CompilerText.StageLeafEmissionPrefix) + 1 + CompilerText.Length(CompilerText.StageLeafEmissionSuffix), False) Then Exit Function
    If Not CompilerText.TryAppend(CompilerText.StageLeafEmissionPrefix, Leaf, Used) Then Exit Function
    Leaf(Used) = CharacterCodes.Digit0 + Ordinal
    Used = Used + 1
    If Not CompilerText.TryAppend(CompilerText.StageLeafEmissionSuffix, Leaf, Used) Then Exit Function
    TryEmissionPath = WindowsPaths.TryResolveSource(Stage, Leaf, Result, Failure)
    Exit Function
Failed:
    Failure = 1
End Function

' Reads the capacity of caller-owned source path records without trusting their count.
Private Intrinsic Function PathCount(ByRef Paths() As ProjectLoader.SourcePath) As Long
Attribute PathCount.UBE_Primitive = "Array.Length"
End Function

' Records an invalid publication request without consuming a prior resource owner.
Private Function InvalidRequest(ByRef Failure As Long) As Boolean
    Failure = 1
    InvalidRequest = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall)
End Function

' Reads canonical spelling and hard-link identity through one owner, closing before the next input.
Private Function ReadIdentity(ByRef Path() As Byte, ByRef Identity() As Byte, ByRef Canonical() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Length As Long
    Dim Status As Boolean
    On Error GoTo Failed
    If FilePrimitives.TryOpen(Path, 2147483647, Token, Length, Failure) = False Then Exit Function
    If FilePrimitives.TryIdentity(Token, Identity, Failure) = False Then GoTo Cleanup
    If WindowsPaths.TryFilePath(Token, Canonical, Failure) = False Then GoTo Cleanup
    ReadIdentity = FileBytes.TryClosePreservingError(Token, Failure)
    Exit Function
Failed:
    Failure = 1
Cleanup:
    Status = FileBytes.TryClosePreservingError(Token, Failure)
End Function

' Compares all twelve identity bytes, covering volume and both file-index words.
Private Function SameIdentity(ByRef First() As Byte, ByRef Second() As Byte) As Boolean
    Dim Index As Long
    Do While Index < 12
        If First(Index) <> Second(Index) Then Exit Function
        Index = Index + 1
    Loop
    SameIdentity = True
End Function

' Rejects one current input's canonical path and hard-link identity as an output destination.
Private Function CheckInput(ByRef InputPath() As Byte, ByRef Output() As Byte, ByRef PhysicalOutput() As Byte, ByRef OutputIdentity() As Byte, ByVal Existing As Boolean, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Canonical() As Byte
    Dim Identity(0 To 11) As Byte
    Dim Same As Boolean
    On Error GoTo Failed
    If ReadIdentity(InputPath, Identity, Canonical, Token, Failure) = False Then Exit Function
    If WindowsPaths.TrySamePath(Canonical, Output, Same, Failure) = False Then Exit Function
    If Same Then GoTo InputAlias
    If Existing Then
        If WindowsPaths.TrySamePath(Canonical, PhysicalOutput, Same, Failure) = False Then Exit Function
        If Same Then GoTo InputAlias
        If SameIdentity(Identity, OutputIdentity) Then GoTo InputAlias
    End If
    CheckInput = True
    Exit Function
InputAlias:
    Failure = 120
    CheckInput = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall)
    Exit Function
Failed:
    Failure = 1
End Function

' Revalidates every admitted source span and current input before any output mutation.
Private Function CheckInputs(ByRef ManifestPath() As Byte, ByRef PathBytes() As Byte, ByRef Paths() As ProjectLoader.SourcePath, ByVal SourceCount As Long, ByRef Output() As Byte, ByRef PhysicalOutput() As Byte, ByRef OutputIdentity() As Byte, ByVal Existing As Boolean, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim InputPath() As Byte
    Dim Index As Long
    Dim Start As Long
    Dim Length As Long
    Dim Total As Long
    On Error GoTo Failed
    If SourceCount < 0 Then CheckInputs = InvalidRequest(Failure): Exit Function
    If SourceCount > PathCount(Paths) Then CheckInputs = InvalidRequest(Failure): Exit Function
    If CheckInput(ManifestPath, Output, PhysicalOutput, OutputIdentity, Existing, Token, Failure) = False Then Exit Function
    Total = BufferPrimitives.ByteStorageLength(PathBytes)
    Do While Index < SourceCount
        Start = Paths(Index).Start
        Length = Paths(Index).Length
        If Start < 0 Or Start > Total Or Length < 1 Or Length > 4096 Then CheckInputs = InvalidRequest(Failure): Exit Function
        If Length > Total - Start Then CheckInputs = InvalidRequest(Failure): Exit Function
        Failure = 3
        If BufferPrimitives.TryResizeBytes(InputPath, Length, False) = False Then Exit Function
        If BufferPrimitives.CopyByteRange(PathBytes, Start, InputPath, 0, Length) = False Then Exit Function
        If CheckInput(InputPath, Output, PhysicalOutput, OutputIdentity, Existing, Token, Failure) = False Then Exit Function
        Index = Index + 1
    Loop
    CheckInputs = True
    Exit Function
Failed:
    Failure = 1
End Function

' Resolves a destination through its existing physical parent and rejects directory or input aliases.
Private Function ResolveDestination(ByRef Requested() As Byte, ByRef Output() As Byte, ByRef Parent() As Byte, ByRef Leaf() As Byte, ByRef ParentIdentity() As Byte, ByRef Identity() As Byte, ByRef Physical() As Byte, ByRef Existing As Boolean, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Full() As Byte
    Dim Length As Long
    Dim Start As Long
    Dim Kind As Long
    Dim Status As Boolean
    On Error GoTo Failed
    Length = BufferPrimitives.ByteStorageLength(Requested)
    If Length < 1 Then ResolveDestination = InvalidRequest(Failure): Exit Function
    If Requested(Length - 1) = 46 Or Requested(Length - 1) = 32 Or Requested(Length - 1) = 92 Or Requested(Length - 1) = 47 Then ResolveDestination = InvalidRequest(Failure): Exit Function
    If WindowsPaths.TryAbsolutePath(Requested, Full, Failure) = False Then Exit Function
    Length = BufferPrimitives.ByteStorageLength(Full)
    Start = Length
    Do While Start > 0
        If Full(Start - 1) = 92 Then Exit Do
        Start = Start - 1
    Loop
    If Start < 1 Or Start = Length Then ResolveDestination = InvalidRequest(Failure): Exit Function
    Failure = 3
    If BufferPrimitives.TryResizeBytes(Leaf, Length - Start, False) = False Then Exit Function
    If BufferPrimitives.CopyByteRange(Full, Start, Leaf, 0, Length - Start) = False Then Exit Function
    If WindowsPaths.TryParent(Full, Parent, Failure) = False Then Exit Function
    If FilePrimitives.TryOpenDirectory(Parent, Token, Failure) = False Then Exit Function
    If FilePrimitives.TryIdentity(Token, ParentIdentity, Failure) = False Then GoTo Cleanup
    If WindowsPaths.TryFilePath(Token, Parent, Failure) = False Then GoTo Cleanup
    If FileBytes.TryClosePreservingError(Token, Failure) = False Then Exit Function
    If WindowsPaths.TryResolveSource(Parent, Leaf, Output, Failure) = False Then Exit Function
    If PathPrimitives.TryKind(Output, Kind, Failure) = False Then Exit Function
    If Kind <> 0 And Kind <> 1 Then ResolveDestination = InvalidRequest(Failure): Exit Function
    If Kind = 1 Then
        If ReadIdentity(Output, Identity, Physical, Token, Failure) = False Then Exit Function
    End If
    Existing = Kind = 1
    ResolveDestination = True
    Exit Function
Failed:
    Failure = 1
Cleanup:
    If Token <> 0 Then Status = FileBytes.TryClosePreservingError(Token, Failure)
End Function

' Shares physical destination resolution between input protection and request reservation.
Private Function ResolveOutput(ByRef Requested() As Byte, ByRef ManifestPath() As Byte, ByRef PathBytes() As Byte, ByRef Paths() As ProjectLoader.SourcePath, ByVal SourceCount As Long, ByRef Output() As Byte, ByRef Parent() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Leaf() As Byte
    Dim Physical() As Byte
    Dim ParentIdentity(0 To 11) As Byte
    Dim Identity(0 To 11) As Byte
    Dim Existing As Boolean
    If Not ResolveDestination(Requested, Output, Parent, Leaf, ParentIdentity, Identity, Physical, Existing, Token, Failure) Then Exit Function
    ResolveOutput = CheckInputs(ManifestPath, PathBytes, Paths, SourceCount, Output, Physical, Identity, Existing, Token, Failure)
End Function

' Uses distinct namespace/file keys and all twelve physical identity bytes without lossy numeric conversion.
Private Function IdentityKey(ByVal NamespaceKey As Boolean, ByRef Identity() As Byte, ByRef Leaf() As Byte, ByRef Key() As Byte) As Boolean
    Dim Index As Long
    Dim Digit As Long
    Dim Length As Long
    If NamespaceKey Then Length = BufferPrimitives.ByteStorageLength(Leaf)
    If Length > 4068 Then Exit Function
    If Not BufferPrimitives.TryResizeBytes(Key, 28 + Length, False) Then Exit Function
    ' The key is ON/ or OF/ (namespace or file), 24 hexadecimal digits, a slash and, for a namespace key, the leaf.
    Key(0) = CharacterCodes.UpperO
    Key(1) = CharacterCodes.UpperF
    If NamespaceKey Then Key(1) = CharacterCodes.UpperN
    Key(2) = CharacterCodes.Slash
    Do While Index < 24
        Digit = Identity(Index \ 2)
        If Index Mod 2 = 0 Then Digit = Digit \ 16 Else Digit = Digit Mod 16
        If Digit < 10 Then Key(Index + 3) = Digit + CharacterCodes.Digit0 Else Key(Index + 3) = Digit - 10 + CharacterCodes.UpperA
        Index = Index + 1
    Loop
    Key(27) = CharacterCodes.Slash
    If Length > 0 Then
        If Not BufferPrimitives.CopyByteRange(Leaf, 0, Key, 28, Length) Then Exit Function
    End If
    IdentityKey = True
End Function

' Holds destination namespace and existing inode ownership before expensive request work.
' Snapshot is parent identity, existence byte and original file identity; failed acquisitions retain cleanup owners.
Public Function TryReserve(ByRef Requested() As Byte, ByRef Output() As Byte, ByRef Snapshot() As Byte, ByRef NameToken As Long, ByRef FileToken As Long, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Parent() As Byte
    Dim Leaf() As Byte
    Dim Physical() As Byte
    Dim Key() As Byte
    Dim ParentIdentity(0 To 11) As Byte
    Dim Identity(0 To 11) As Byte
    Dim Existing As Boolean
    On Error GoTo Failed
    If NameToken <> 0 Or FileToken <> 0 Or Token <> 0 Then TryReserve = InvalidRequest(Failure): Exit Function
    If Not ResolveDestination(Requested, Output, Parent, Leaf, ParentIdentity, Identity, Physical, Existing, Token, Failure) Then Exit Function
    Failure = 8
    If Not BufferPrimitives.TryResizeBytes(Snapshot, 25, False) Then Exit Function
    If Not BufferPrimitives.CopyByteRange(ParentIdentity, 0, Snapshot, 0, 12) Then Exit Function
    Snapshot(12) = 0
    If Existing Then Snapshot(12) = 1
    If Not BufferPrimitives.CopyByteRange(Identity, 0, Snapshot, 13, 12) Then Exit Function
    If Not IdentityKey(True, ParentIdentity, Leaf, Key) Then Exit Function
    If Not LeasePrimitives.TryAcquire(Key, NameToken, Failure) Then Exit Function
    If Existing Then
        Failure = 8
        If Not IdentityKey(False, Identity, Leaf, Key) Then Exit Function
        If Not LeasePrimitives.TryAcquire(Key, FileToken, Failure) Then Exit Function
    End If
    TryReserve = TryValidateReservation(Output, Snapshot, Token, Failure)
    Exit Function
Failed:
    Failure = 1
End Function

' Refuses a changed parent or target identity before publication; it never takes ownership of a replacement.
Public Function TryValidateReservation(ByRef Output() As Byte, ByRef Snapshot() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Checked() As Byte
    Dim Parent() As Byte
    Dim Leaf() As Byte
    Dim Physical() As Byte
    Dim ParentIdentity(0 To 11) As Byte
    Dim Identity(0 To 11) As Byte
    Dim Existing As Boolean
    Dim Index As Long
    On Error GoTo Failed
    If Token <> 0 Or BufferPrimitives.ByteStorageLength(Snapshot) <> 25 Then TryValidateReservation = InvalidRequest(Failure): Exit Function
    If Not ResolveDestination(Output, Checked, Parent, Leaf, ParentIdentity, Identity, Physical, Existing, Token, Failure) Then Exit Function
    If Existing <> (Snapshot(12) = 1) Then GoTo Changed
    Do While Index < 12
        If ParentIdentity(Index) <> Snapshot(Index) Then GoTo Changed
        If Existing Then
            If Identity(Index) <> Snapshot(Index + 13) Then GoTo Changed
        End If
        Index = Index + 1
    Loop
    Failure = 0
    TryValidateReservation = True
    Exit Function
Changed:
    Failure = 19
    TryValidateReservation = FilePrimitives.SetError(ErrorNumbers.FileAlreadyExists)
    Exit Function
Failed:
    Failure = 1
End Function

' Reserves the staged inode before it becomes visible under the destination name.
Public Function TryReserveStage(ByRef Stage() As Byte, ByVal Kind As Long, ByRef StageToken As Long, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Path() As Byte
    Dim Physical() As Byte
    Dim Identity(0 To 11) As Byte
    Dim Key() As Byte
    On Error GoTo Failed
    If StageToken <> 0 Or Token <> 0 Then TryReserveStage = InvalidRequest(Failure): Exit Function
    If Not TryStagePath(Stage, Kind, Path, Failure) Then Exit Function
    If Not ReadIdentity(Path, Identity, Physical, Token, Failure) Then Exit Function
    Failure = 8
    If Not IdentityKey(False, Identity, Path, Key) Then Exit Function
    TryReserveStage = LeasePrimitives.TryAcquire(Key, StageToken, Failure)
    Exit Function
Failed:
    Failure = 1
End Function

' Releases a lease without replacing an earlier request failure; a failed close keeps the owner for retry.
Public Function TryRelease(ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim PrimaryFailure As Long
    PrimaryFailure = Failure
    Dim PrimaryError As Long
    PrimaryError = Err.Number
    Dim CloseFailure As Long
    Dim Status As Boolean
    Dim Closed As Boolean
    If Token = 0 Then TryRelease = True: Exit Function
    Closed = LeasePrimitives.TryClose(Token, CloseFailure)
    TryRelease = Closed
    If PrimaryFailure <> 0 Or Closed Then
        Failure = PrimaryFailure
        Status = FilePrimitives.SetError(PrimaryError)
    Else
        Failure = CloseFailure
    End If
End Function

' Independently protects one additional support/tool input without extending project source records.
Public Function TryProtectPath(ByRef InputPath() As Byte, ByRef Output() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim NoBytes() As Byte
    Dim NoPaths() As ProjectLoader.SourcePath
    Dim Checked() As Byte
    Dim Parent() As Byte
    On Error GoTo Failed
    If Token <> 0 Then TryProtectPath = InvalidRequest(Failure): Exit Function
    Failure = 0
    TryProtectPath = ResolveOutput(Output, InputPath, NoBytes, NoPaths, 0, Checked, Parent, Token, Failure)
    Exit Function
Failed:
    Failure = 1
End Function

' Creates the bounded .ube-<monotonic tick>-<attempt> leaf in ordinary counted-byte code.
Private Function StageName(ByVal Tick As LongLong, ByVal Attempt As Long, ByRef Result() As Byte) As Boolean
    Dim Buffer(0 To 63) As Byte
    Dim Used As Long
    On Error GoTo Failed
    If Not CompilerText.TryAppend(CompilerText.StageLeafStagePrefix, Buffer, Used) Then Exit Function
    If ByteText.TryAppendInteger(Buffer, Used, Tick) = False Then Exit Function
    Buffer(Used) = CharacterCodes.MinusSign
    Used = Used + 1
    If ByteText.TryAppendInteger(Buffer, Used, Attempt) = False Then Exit Function
    If BufferPrimitives.TryResizeBytes(Buffer, Used, True) = False Then Exit Function
    StageName = BufferPrimitives.TryCopyBytes(Result, Buffer)
    Exit Function
Failed:
    Exit Function
End Function

' Prepares scratch canonical paths and reserves one adjacent directory without reusing another request's stage.
Public Function TryPrepare(ByRef Requested() As Byte, ByRef ManifestPath() As Byte, ByRef PathBytes() As Byte, ByRef Paths() As ProjectLoader.SourcePath, ByVal SourceCount As Long, ByRef Output() As Byte, ByRef Stage() As Byte, ByRef StageOwned As Boolean, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Parent() As Byte
    Dim Leaf() As Byte
    Dim Candidate() As Byte
    Dim Tick As LongLong
    Dim Attempt As Long
    Dim OriginalError As Long
    Dim Status As Boolean
    On Error GoTo Failed
    If Token <> 0 Or StageOwned Then TryPrepare = InvalidRequest(Failure): Exit Function
    Failure = 0
    If ResolveOutput(Requested, ManifestPath, PathBytes, Paths, SourceCount, Output, Parent, Token, Failure) = False Then Exit Function
    If SystemPrimitives.TryMonotonicMilliseconds(Tick, Failure) = False Then Exit Function
    If Tick < 0 Then TryPrepare = InvalidRequest(Failure): Exit Function
    OriginalError = Err.Number
    Do While Attempt < 128
        Failure = 3
        If StageName(Tick, Attempt, Leaf) = False Then Exit Function
        If WindowsPaths.TryResolveSource(Parent, Leaf, Candidate, Failure) = False Then Exit Function
        If BufferPrimitives.ByteStorageLength(Candidate) > 4076 Then TryPrepare = InvalidRequest(Failure): Exit Function
        Failure = 3
        If BufferPrimitives.TryCopyBytes(Stage, Candidate) = False Then Exit Function
        If DirectoryPrimitives.TryCreate(Stage, Failure) Then
            StageOwned = True
            TryPrepare = True
            Exit Function
        End If
        If Failure <> 17 Then Exit Function
        Status = FilePrimitives.SetError(OriginalError)
        Attempt = Attempt + 1
    Loop
    Failure = 121
    TryPrepare = FilePrimitives.SetError(ErrorNumbers.FileAlreadyExists)
    Exit Function
Failed:
    Failure = 1
End Function

' Rechecks destination/input aliases immediately before atomically replacing it with a closed validated stage file.
Public Function TryCommit(ByRef ManifestPath() As Byte, ByRef PathBytes() As Byte, ByRef Paths() As ProjectLoader.SourcePath, ByVal SourceCount As Long, ByRef Output() As Byte, ByRef Stage() As Byte, ByVal StageOwned As Boolean, ByVal Kind As Long, ByRef Token As Long, ByRef Failure As Long) As Boolean
    Dim Checked() As Byte
    Dim Parent() As Byte
    Dim Source() As Byte
    Dim Same As Boolean
    On Error GoTo Failed
    If Token <> 0 Or StageOwned = False Then TryCommit = InvalidRequest(Failure): Exit Function
    If Kind <> InputIR And Kind <> Executable Then TryCommit = InvalidRequest(Failure): Exit Function
    Failure = 0
    If ResolveOutput(Output, ManifestPath, PathBytes, Paths, SourceCount, Checked, Parent, Token, Failure) = False Then Exit Function
    If WindowsPaths.TrySamePath(Output, Checked, Same, Failure) = False Then Exit Function
    If Same = False Then TryCommit = InvalidRequest(Failure): Exit Function
    If TryStagePath(Stage, Kind, Source, Failure) = False Then Exit Function
    TryCommit = FilePrimitives.TryReplace(Source, Checked, Failure)
    Exit Function
Failed:
    Failure = 1
End Function

' Removes only reviewed leaves and the empty owned directory; failures keep ownership available for retry.
Public Function TryDiscard(ByRef Stage() As Byte, ByRef StageOwned As Boolean, ByRef Failure As Long) As Boolean
    Dim Path() As Byte
    Dim Kind As Long
    Kind = 1
    Dim PrimaryFailure As Long
    Dim PrimaryError As Long
    Dim CleanupFailure As Long
    Dim Status As Boolean
    On Error GoTo Failed
    If StageOwned = False Then TryDiscard = True: Exit Function
    PrimaryFailure = Failure
    PrimaryError = Err.Number
    Do While Kind <= CompilerLog
        If TryStagePath(Stage, Kind, Path, CleanupFailure) = False Then GoTo Rejected
        If FilePrimitives.TryDelete(Path, CleanupFailure) = False Then
            If CleanupFailure <> 18 Then GoTo Rejected
        End If
        Kind = Kind + 1
    Loop
    Kind = 0
    Do While Kind <= 2
        If Not TryEmissionPath(Stage, Kind, Path, CleanupFailure) Then GoTo Rejected
        If Not FilePrimitives.TryDelete(Path, CleanupFailure) Then
            If CleanupFailure <> 18 Then GoTo Rejected
        End If
        Kind = Kind + 1
    Loop
    If DirectoryPrimitives.TryRemove(Stage, CleanupFailure) = False Then GoTo Rejected
    StageOwned = False
    Failure = PrimaryFailure
    Status = FilePrimitives.SetError(PrimaryError)
    TryDiscard = True
    Exit Function
Failed:
    CleanupFailure = 1
Rejected:
    Failure = CleanupFailure
    If PrimaryFailure <> 0 Then
        Failure = PrimaryFailure
        Status = FilePrimitives.SetError(PrimaryError)
    End If
End Function


