UBE SOURCE 1 MODULE
Attribute UBE_Name = "WindowsArguments"
' Encodes counted arguments for Windows child-process command lines without shell interpretation.

' The longest command line, or one encoded argument, in bytes.
Private Const MaximumCommandLineBytes As Long = 131072

' Appends one quoted argument atomically; the caller supplies any separating space.
Public Function TryAppendQuotedArgument(ByRef Source() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef Destination() As Byte, ByRef Used As Long) As Boolean
    Dim Scratch() As Byte
    Dim Capacity As Long
    Dim Needed As Long
    Dim Index As Long
    Dim Slashes As Long
    Dim Copies As Long
    Dim Position As Long
    Dim Value As Byte
    On Error GoTo Failed
    Capacity = BufferPrimitives.ByteStorageLength(Source)
    If Start < 0 Or Count < 0 Or Used < 0 Then TryAppendQuotedArgument = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    If Start > Capacity Then TryAppendQuotedArgument = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Count > Capacity - Start Then TryAppendQuotedArgument = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    Capacity = BufferPrimitives.ByteStorageLength(Destination)
    If Used > Capacity Then TryAppendQuotedArgument = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    Needed = 2
    Do While Index < Count
        Value = Source(Start + Index)
        If Value = 0 Then TryAppendQuotedArgument = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
        If Value = CharacterCodes.Backslash Then
            Slashes = Slashes + 1
        Else
            Needed = Needed + Slashes + 1
            If Value = CharacterCodes.Quote Then Needed = Needed + Slashes + 1
            Slashes = 0
        End If
        Index = Index + 1
    Loop
    Needed = Needed + Slashes + Slashes
    If Needed > MaximumCommandLineBytes Or Needed > Capacity - Used Then TryAppendQuotedArgument = FilePrimitives.SetError(ErrorNumbers.SubscriptOutOfRange): Exit Function
    If Not BufferPrimitives.TryResizeBytes(Scratch, Needed, False) Then Exit Function
    Scratch(0) = CharacterCodes.Quote
    Position = 1
    Index = 0
    Slashes = 0
    Do While Index < Count
        Value = Source(Start + Index)
        If Value = CharacterCodes.Backslash Then
            Slashes = Slashes + 1
        Else
            Copies = Slashes
            If Value = CharacterCodes.Quote Then Copies = Slashes + Slashes + 1
            Do While Copies > 0
                Scratch(Position) = CharacterCodes.Backslash
                Position = Position + 1
                Copies = Copies - 1
            Loop
            Scratch(Position) = Value
            Position = Position + 1
            Slashes = 0
        End If
        Index = Index + 1
    Loop
    Copies = Slashes + Slashes
    Do While Copies > 0
        Scratch(Position) = CharacterCodes.Backslash
        Position = Position + 1
        Copies = Copies - 1
    Loop
    Scratch(Position) = CharacterCodes.Quote
    If Not BufferPrimitives.CopyByteRange(Scratch, 0, Destination, Used, Needed) Then Exit Function
    Used = Used + Needed
    TryAppendQuotedArgument = True
    Exit Function
Failed:
    TryAppendQuotedArgument = False
End Function

' Reads one zero-based argument from a nonempty raw Windows command line, preserving output on failure.
Public Function TryReadArgument(ByRef CommandLine() As Byte, ByVal Requested As Long, ByRef Destination() As Byte, ByRef Found As Boolean) As Boolean
    Dim Scratch() As Byte
    Dim Result() As Byte
    Dim Length As Long
    Dim Index As Long
    Dim Argument As Long
    Dim Used As Long
    Dim Quotes As Long
    Dim Slashes As Long
    Dim Pairs As Long
    Dim SequenceWidth As Long
    Dim Units As Long
    Dim Value As Byte
    On Error GoTo Failed
    Length = BufferPrimitives.ByteStorageLength(CommandLine)
    If Requested < 0 Or Length < 1 Or Length > MaximumCommandLineBytes Then TryReadArgument = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
    Do While Index < Length
        If CommandLine(Index) = 0 Then TryReadArgument = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
        If Not Utf8.TrySequenceWidth(CommandLine, Index, Length, SequenceWidth, Units) Then TryReadArgument = FilePrimitives.SetError(ErrorNumbers.InvalidProcedureCall): Exit Function
        Index = Index + SequenceWidth
    Loop
    If Not BufferPrimitives.TryResizeBytes(Scratch, Length, False) Then Exit Function
    Index = 0
    ' Windows treats the executable spelling separately: backslashes are literal here.
    If CommandLine(0) = CharacterCodes.Quote Then
        Index = 1
        Do While Index < Length
            Value = CommandLine(Index)
            Index = Index + 1
            If Value = CharacterCodes.Quote Then Exit Do
            Scratch(Used) = Value
            Used = Used + 1
        Loop
    Else
        Do While Index < Length
            Value = CommandLine(Index)
            If Value = CharacterCodes.Space Or Value = CharacterCodes.HorizontalTab Then Exit Do
            Scratch(Used) = Value
            Used = Used + 1
            Index = Index + 1
        Loop
    End If
    If Requested = 0 Then GoTo Publish
    Do
        Do While Index < Length
            Value = CommandLine(Index)
            If Value <> CharacterCodes.Space And Value <> CharacterCodes.HorizontalTab Then Exit Do
            Index = Index + 1
        Loop
        If Index = Length Then Found = False: TryReadArgument = True: Exit Function
        Argument = Argument + 1
        Used = 0
        Quotes = 0
        Slashes = 0
        Do While Index < Length
            Value = CommandLine(Index)
            If Quotes = 0 Then
                If Value = CharacterCodes.Space Or Value = CharacterCodes.HorizontalTab Then Exit Do
            End If
            If Value = CharacterCodes.Backslash Then
                Scratch(Used) = Value
                Used = Used + 1
                Slashes = Slashes + 1
                Index = Index + 1
            ElseIf Value = CharacterCodes.Quote Then
                Pairs = 0
                Do While Slashes >= 2
                    Pairs = Pairs + 1
                    Slashes = Slashes - 2
                Loop
                Used = Used - Pairs
                If Slashes = 0 Then
                    Quotes = Quotes + 1
                Else
                    Scratch(Used - 1) = CharacterCodes.Quote
                End If
                Index = Index + 1
                Slashes = 0
                Do While Index < Length
                    If CommandLine(Index) <> CharacterCodes.Quote Then Exit Do
                    Quotes = Quotes + 1
                    If Quotes = 3 Then
                        Scratch(Used) = CharacterCodes.Quote
                        Used = Used + 1
                        Quotes = 0
                    End If
                    Index = Index + 1
                Loop
                If Quotes = 2 Then Quotes = 0
            Else
                Scratch(Used) = Value
                Used = Used + 1
                Slashes = 0
                Index = Index + 1
            End If
        Loop
        If Argument = Requested Then GoTo Publish
    Loop
Publish:
    If Not BufferPrimitives.TryResizeBytes(Result, Used, False) Then Exit Function
    If Not BufferPrimitives.CopyByteRange(Scratch, 0, Result, 0, Used) Then Exit Function
    If Not BufferPrimitives.TryCopyBytes(Destination, Result) Then Exit Function
    Found = True
    TryReadArgument = True
    Exit Function
Failed:
    TryReadArgument = False
End Function
