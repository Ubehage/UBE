UBE SOURCE 1 MODULE
Attribute UBE_Name = "WindowsPaths"
' Applies bounded Windows path policy using ordinary byte algorithms and OS ordinal comparison.

' The longest path these helpers accept or return, in UTF-8 bytes.
Private Const MaximumPathBytes As Long = 4096

' Reported through the Failure argument when these helpers cannot allocate
' storage. It differs from FileFailures.AllocationFailed, which only TryFilePath
' and TryAbsolutePath report. The test folder's README
' (bootstrap/tests/windows-paths) documents the values.
Private Const PathAllocationFailure As Long = 3

' Lengths in bytes of the fixed path openings: C:\  \\  \\?\  \\?\UNC\
Private Const DriveRootLength As Long = 3
Private Const UncPrefixLength As Long = 2
Private Const ExtendedPrefixLength As Long = 4
Private Const ExtendedUncPrefixLength As Long = 8

' Obtains normalized physical spelling from an already acquired file or directory owner.
Public Function TryFilePath(ByVal Token As Long, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Scratch() As Byte
    Dim Count As Long
    On Error GoTo Failed
    Failure = FileFailures.AllocationFailed
    If Not BufferPrimitives.TryResizeBytes(Scratch, MaximumPathBytes, False) Then Exit Function
    If Not FilePrimitives.TryFinalPath(Token, Scratch, Count, Failure) Then Exit Function
    If Count < 1 Or Count > MaximumPathBytes Then Failure = FileFailures.InvalidRequest: Exit Function
    Failure = FileFailures.AllocationFailed
    If Not BufferPrimitives.TryResizeBytes(Scratch, Count, True) Then Exit Function
    TryFilePath = TryNormalizePhysical(Scratch, Result, Failure)
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Resolves a caller-supplied path lexically; this alone is not physical containment evidence.
Public Function TryAbsolutePath(ByRef Requested() As Byte, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Scratch() As Byte
    Dim Count As Long
    On Error GoTo Failed
    Failure = FileFailures.AllocationFailed
    If Not BufferPrimitives.TryResizeBytes(Scratch, MaximumPathBytes, False) Then Exit Function
    If Not PathPrimitives.TryFullPath(Requested, Scratch, Count, Failure) Then Exit Function
    If Count < 1 Or Count > MaximumPathBytes Then Failure = FileFailures.InvalidRequest: Exit Function
    Failure = FileFailures.AllocationFailed
    If Not BufferPrimitives.TryResizeBytes(Scratch, Count, True) Then Exit Function
    TryAbsolutePath = TryNormalizePhysical(Scratch, Result, Failure)
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Records invalid path policy without replacing caller-owned result arrays or Boolean outputs.
Private Function InvalidPath(ByRef Failure As Long) As Boolean
    Failure = FileFailures.InvalidRequest
    InvalidPath = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall)
End Function

' Validates strict nonempty UTF-8 and the counted file-path size boundary.
Private Function ValidText(ByRef Value() As Byte, ByRef Failure As Long) As Boolean
    Dim Length As Long
    Dim Index As Long
    Dim ByteWidth As Long
    Dim Units As Long
    On Error GoTo Failed
    Length = BufferPrimitives.ByteStorageLength(Value)
    If Length < 1 Or Length > MaximumPathBytes Then ValidText = InvalidPath(Failure): Exit Function
    Do While Index < Length
        If Value(Index) = 0 Then ValidText = InvalidPath(Failure): Exit Function
        If Not Utf8.TrySequenceWidth(Value, Index, Length, ByteWidth, Units) Then ValidText = InvalidPath(Failure): Exit Function
        Index = Index + ByteWidth
    Loop
    ValidText = True
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Copies a logical prefix through private storage before atomic replacement, including aliased arrays.
Private Function CopyPrefix(ByRef Source() As Byte, ByVal Count As Long, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Candidate() As Byte
    On Error GoTo Failed
    If Not BufferPrimitives.TryResizeBytes(Candidate, Count, False) Then Failure = PathAllocationFailure: Exit Function
    If Not BufferPrimitives.CopyByteRange(Source, 0, Candidate, 0, Count) Then Failure = FileFailures.InvalidRequest: Exit Function
    If Not BufferPrimitives.TryCopyBytes(Result, Candidate) Then Failure = PathAllocationFailure: Exit Function
    CopyPrefix = True
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Checks absolute drive or UNC spelling and returns the root's minimum preserved byte extent.
Private Function RootExtent(ByRef Path() As Byte, ByRef RootLength As Long, ByRef Failure As Long) As Boolean
    Dim Length As Long
    Dim Index As Long
    Dim Start As Long
    Dim ComponentLength As Long
    Dim Value As Long
    Dim Drive As Boolean
    Length = BufferPrimitives.ByteStorageLength(Path)
    If Length < DriveRootLength Then RootExtent = InvalidPath(Failure): Exit Function
    Value = Path(0)
    Drive = (Value >= CharacterCodes.UpperA And Value <= CharacterCodes.UpperZ) Or (Value >= CharacterCodes.LowerA And Value <= CharacterCodes.LowerZ)
    Drive = Drive And Path(1) = CharacterCodes.Colon And Path(2) = CharacterCodes.Backslash
    If Drive Then
        RootLength = DriveRootLength
        Start = DriveRootLength
    Else
        If Path(0) <> CharacterCodes.Backslash Or Path(1) <> CharacterCodes.Backslash Then RootExtent = InvalidPath(Failure): Exit Function
        Index = UncPrefixLength
        Do While Index < Length
            If Path(Index) = CharacterCodes.Backslash Then Exit Do
            Index = Index + 1
        Loop
        If Index = UncPrefixLength Or Index = Length Then RootExtent = InvalidPath(Failure): Exit Function
        Start = Index + 1
        Index = Start
        Do While Index < Length
            If Path(Index) = CharacterCodes.Backslash Then Exit Do
            Index = Index + 1
        Loop
        If Index = Start Then RootExtent = InvalidPath(Failure): Exit Function
        RootLength = Index
        Start = UncPrefixLength
    End If
    Index = 0
    Do While Index < Length
        Value = Path(Index)
        If Value < CharacterCodes.Space Or Value = CharacterCodes.Quote Or Value = CharacterCodes.Asterisk Or Value = CharacterCodes.LessThanSign Or Value = CharacterCodes.GreaterThanSign Or Value = CharacterCodes.QuestionMark Or Value = CharacterCodes.VerticalBar Then RootExtent = InvalidPath(Failure): Exit Function
        If Value = CharacterCodes.Colon Then
            If Not Drive Or Index <> 1 Then RootExtent = InvalidPath(Failure): Exit Function
        End If
        Index = Index + 1
    Loop
    Index = Start
    Do While Index <= Length
        Value = CharacterCodes.Backslash
        If Index < Length Then Value = Path(Index)
        If Value = CharacterCodes.Backslash Then
            ComponentLength = Index - Start
            If ComponentLength = 0 And Index < Length Then RootExtent = InvalidPath(Failure): Exit Function
            If ComponentLength = 1 Then
                If Path(Start) = CharacterCodes.Period Then RootExtent = InvalidPath(Failure): Exit Function
            End If
            If ComponentLength = 2 Then
                If Path(Start) = CharacterCodes.Period And Path(Start + 1) = CharacterCodes.Period Then RootExtent = InvalidPath(Failure): Exit Function
            End If
            Start = Index + 1
        End If
        Index = Index + 1
    Loop
    RootExtent = True
End Function

' Normalizes reviewed final/full-path namespace spellings; it performs no filesystem identity check.
Public Function TryNormalizePhysical(ByRef InputPath() As Byte, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Candidate() As Byte
    Dim Length As Long
    Dim Skip As Long
    Dim Prefix As Long
    Dim Index As Long
    Dim Used As Long
    Dim RootLength As Long
    Dim Value As Byte
    On Error GoTo Failed
    Failure = FileFailures.Success
    If Not ValidText(InputPath, Failure) Then Exit Function
    Length = BufferPrimitives.ByteStorageLength(InputPath)
    If Length >= ExtendedPrefixLength Then
        If InputPath(0) = CharacterCodes.Backslash And InputPath(1) = CharacterCodes.Backslash And InputPath(2) = CharacterCodes.QuestionMark And InputPath(3) = CharacterCodes.Backslash Then
            Skip = ExtendedPrefixLength
            If Length >= ExtendedUncPrefixLength Then
                If (InputPath(4) = CharacterCodes.UpperU Or InputPath(4) = CharacterCodes.LowerU) And (InputPath(5) = CharacterCodes.UpperN Or InputPath(5) = CharacterCodes.LowerN) And (InputPath(6) = CharacterCodes.UpperC Or InputPath(6) = CharacterCodes.LowerC) And InputPath(7) = CharacterCodes.Backslash Then Skip = ExtendedUncPrefixLength: Prefix = UncPrefixLength
            End If
        End If
    End If
    Used = Length - Skip + Prefix
    If Not BufferPrimitives.TryResizeBytes(Candidate, Used, False) Then Failure = PathAllocationFailure: Exit Function
    If Prefix = UncPrefixLength Then Candidate(0) = CharacterCodes.Backslash: Candidate(1) = CharacterCodes.Backslash
    Index = Skip
    Do While Index < Length
        Value = InputPath(Index)
        If Value = CharacterCodes.Slash Then Value = CharacterCodes.Backslash
        Candidate(Index - Skip + Prefix) = Value
        Index = Index + 1
    Loop
    If Not RootExtent(Candidate, RootLength, Failure) Then Exit Function
    Do While Used > RootLength
        If Candidate(Used - 1) <> CharacterCodes.Backslash Then Exit Do
        Used = Used - 1
    Loop
    TryNormalizePhysical = CopyPrefix(Candidate, Used, Result, Failure)
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Returns an absolute parent while preserving drive and UNC roots when already at the root.
Public Function TryParent(ByRef Path() As Byte, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Normalized() As Byte
    Dim RootLength As Long
    Dim Length As Long
    On Error GoTo Failed
    Failure = FileFailures.Success
    If Not TryNormalizePhysical(Path, Normalized, Failure) Then Exit Function
    If Not RootExtent(Normalized, RootLength, Failure) Then Exit Function
    Length = BufferPrimitives.ByteStorageLength(Normalized)
    Do While Length > RootLength
        Length = Length - 1
        If Normalized(Length) = CharacterCodes.Backslash Then Exit Do
    Loop
    TryParent = CopyPrefix(Normalized, Length, Result, Failure)
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Compares complete normalized names using Windows ordinal Unicode case-insensitive equality.
Public Function TrySamePath(ByRef First() As Byte, ByRef Second() As Byte, ByRef Same As Boolean, ByRef Failure As Long) As Boolean
    Dim LeftPath() As Byte
    Dim RightPath() As Byte
    Dim Ordering As Long
    On Error GoTo Failed
    Failure = FileFailures.Success
    If Not TryNormalizePhysical(First, LeftPath, Failure) Then Exit Function
    If Not TryNormalizePhysical(Second, RightPath, Failure) Then Exit Function
    If Not PathPrimitives.TryCompareOrdinal(LeftPath, RightPath, Ordering, Failure) Then Exit Function
    Same = Ordering = 0
    TrySamePath = True
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Compares whole directory prefixes without assuming case-equivalent Unicode has equal UTF-8 byte lengths.
Public Function TryIsWithin(ByRef Root() As Byte, ByRef Path() As Byte, ByRef Within As Boolean, ByRef Failure As Long) As Boolean
    Dim Directory() As Byte
    Dim Normalized() As Byte
    Dim Prefix() As Byte
    Dim Compared() As Byte
    Dim Length As Long
    Dim Index As Long
    Dim Separators As Long
    Dim Seen As Long
    Dim Ordering As Long
    On Error GoTo Failed
    Failure = FileFailures.Success
    If Not TryNormalizePhysical(Root, Directory, Failure) Then Exit Function
    If Not TryNormalizePhysical(Path, Normalized, Failure) Then Exit Function
    Length = BufferPrimitives.ByteStorageLength(Directory)
    If Directory(Length - 1) <> CharacterCodes.Backslash Then Length = Length + 1
    If Length > MaximumPathBytes Then TryIsWithin = InvalidPath(Failure): Exit Function
    If Not BufferPrimitives.TryResizeBytes(Prefix, Length, False) Then Failure = PathAllocationFailure: Exit Function
    If Not BufferPrimitives.CopyByteRange(Directory, 0, Prefix, 0, BufferPrimitives.ByteStorageLength(Directory)) Then Failure = FileFailures.InvalidRequest: Exit Function
    Prefix(Length - 1) = CharacterCodes.Backslash
    Do While Index < Length
        If Prefix(Index) = CharacterCodes.Backslash Then Separators = Separators + 1
        Index = Index + 1
    Loop
    Index = 0
    Length = BufferPrimitives.ByteStorageLength(Normalized)
    Do While Index < Length
        If Normalized(Index) = CharacterCodes.Backslash Then Seen = Seen + 1
        Index = Index + 1
        If Seen = Separators Then Exit Do
    Loop
    If Seen <> Separators Or Index = Length Then Within = False: TryIsWithin = True: Exit Function
    If Not CopyPrefix(Normalized, Index, Compared, Failure) Then Exit Function
    If Not PathPrimitives.TryCompareOrdinal(Prefix, Compared, Ordering, Failure) Then Exit Function
    Within = Ordering = 0
    TryIsWithin = True
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function

' Resolves a safe relative source spelling, then enforces lexical directory containment on its OS-normalized path.
Public Function TryResolveSource(ByRef Root() As Byte, ByRef Relative() As Byte, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
    Dim Directory() As Byte
    Dim Joined() As Byte
    Dim Full() As Byte
    Dim Exact() As Byte
    Dim Normalized() As Byte
    Dim RootLength As Long
    Dim Length As Long
    Dim Index As Long
    Dim Used As Long
    Dim Value As Byte
    Dim Within As Boolean
    On Error GoTo Failed
    Failure = FileFailures.Success
    If Not TryNormalizePhysical(Root, Directory, Failure) Then Exit Function
    If Not ValidText(Relative, Failure) Then Exit Function
    Length = BufferPrimitives.ByteStorageLength(Relative)
    If Relative(0) = CharacterCodes.Backslash Or Relative(0) = CharacterCodes.Slash Then TryResolveSource = InvalidPath(Failure): Exit Function
    Do While Index < Length
        Value = Relative(Index)
        If Value < CharacterCodes.Space Or Value = CharacterCodes.Quote Or Value = CharacterCodes.Asterisk Or Value = CharacterCodes.Colon Or Value = CharacterCodes.LessThanSign Or Value = CharacterCodes.GreaterThanSign Or Value = CharacterCodes.QuestionMark Or Value = CharacterCodes.VerticalBar Then TryResolveSource = InvalidPath(Failure): Exit Function
        Index = Index + 1
    Loop
    RootLength = BufferPrimitives.ByteStorageLength(Directory)
    If Directory(RootLength - 1) <> CharacterCodes.Backslash Then RootLength = RootLength + 1
    If Length > MaximumPathBytes - RootLength Then TryResolveSource = InvalidPath(Failure): Exit Function
    If Not BufferPrimitives.TryResizeBytes(Joined, RootLength + Length, False) Then Failure = PathAllocationFailure: Exit Function
    If Not BufferPrimitives.CopyByteRange(Directory, 0, Joined, 0, BufferPrimitives.ByteStorageLength(Directory)) Then Failure = FileFailures.InvalidRequest: Exit Function
    Joined(RootLength - 1) = CharacterCodes.Backslash
    Index = 0
    Do While Index < Length
        Value = Relative(Index)
        If Value = CharacterCodes.Slash Then Value = CharacterCodes.Backslash
        Joined(RootLength + Index) = Value
        Index = Index + 1
    Loop
    If Not BufferPrimitives.TryResizeBytes(Full, MaximumPathBytes, False) Then Failure = PathAllocationFailure: Exit Function
    If Not PathPrimitives.TryFullPath(Joined, Full, Used, Failure) Then Exit Function
    If Not CopyPrefix(Full, Used, Exact, Failure) Then Exit Function
    If Not TryNormalizePhysical(Exact, Normalized, Failure) Then Exit Function
    If Not TryIsWithin(Directory, Normalized, Within, Failure) Then Exit Function
    If Not Within Then TryResolveSource = InvalidPath(Failure): Exit Function
    If Not BufferPrimitives.TryCopyBytes(Result, Normalized) Then Failure = PathAllocationFailure: Exit Function
    TryResolveSource = True
    Exit Function
Failed:
    Failure = FileFailures.InvalidRequest
End Function
