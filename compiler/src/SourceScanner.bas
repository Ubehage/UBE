Attribute VB_Name = "SourceScanner"
' Scans immutable zero-based UTF-8 bytes into retained spans; source storage must outlive its tokens.
Public Const WordToken As Long = 1
Public Const IdentifierToken As Long = 2
Public Const NumberToken As Long = 3
Public Const StringToken As Long = 4
Public Const SymbolToken As Long = 5
Public Const NewlineToken As Long = 6
Public Const EndToken As Long = 7
Public Const Cancelled As Long = 104

' Diagnostic codes and reasons. Each code is followed by the reasons it is reported with.
' The numbers are part of the compiler's output and are listed in
' ../../bootstrap/SOURCE-SCANNING.md; do not renumber them.

' Code: the source is not valid text.
Private Const InvalidText As Long = 1
Private Const InvalidUtf8 As Long = 1
Private Const ControlCharacter As Long = 2
Private Const LoneCarriageReturn As Long = 3

' Code: a token is malformed, or the caller asked for an invalid range.
Private Const MalformedToken As Long = 2
Private Const UnterminatedQuote As Long = 1
Private Const MalformedNumber As Long = 2
Private Const MalformedContinuation As Long = 3
Private Const InvalidCharacter As Long = 4
Private Const UnterminatedAssembly As Long = 5
Private Const InvalidScanRange As Long = 6

' Code: the source uses a form the compiler does not support.
Private Const UnsupportedForm As Long = 3
Private Const InlineAssembly As Long = 1
Private Const UnsupportedCharacter As Long = 2

' Code: a size limit was exceeded.
Private Const LimitExceeded As Long = 4
Private Const SourceTooLong As Long = 1
Private Const TokenTooLong As Long = 2
Private Const TooManyTokens As Long = 3
Private Const IdentifierTooLong As Long = 4

' Code: token storage could not be allocated, grown or published.
Private Const StorageFailure As Long = 5
Private Const TokenStorage As Long = 1

' Code: an unexpected run-time error was caught; Err keeps its number.
Private Const InternalFailure As Long = 6
Private Const PropagatedError As Long = 1

Public Type SourceToken
    Kind As Long
    ByteStart As Long
    ByteLength As Long
    [Line] As Long
    Column As Long
    Utf16Start As Long
    Utf16Length As Long
End Type

Public Type ScanDiagnostic
    Code As Long
    Reason As Long
    ByteOffset As Long
    Utf16Offset As Long
    [Line] As Long
    Column As Long
End Type

Public Type SourcePosition
    ByteOffset As Long
    Utf16Offset As Long
    [Line] As Long
    Column As Long
End Type

Public Const EndSpan As Long = 0
Public Const LogicalLineSpan As Long = 1
Public Const AssemblySpan As Long = 2

Public Type SourceSpan
    Start As SourcePosition
    Finish As SourcePosition
    Kind As Long
End Type

Private Intrinsic Function SpanLength(ByRef Values() As SourceSpan) As Long
Attribute SpanLength.UBE_Primitive = "Array.Length"
End Function

' Grows retained token records through the existing typed array storage primitive.
Private Intrinsic Function ResizeTokens(ByRef Values() As SourceToken, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeTokens.UBE_Primitive = "Array.TryResize"
End Function

' Scans a quoted spelling, decoding only escape length for the ASCII identifier bound.
Private Function ScanQuoted(ByRef Source() As Byte, ByVal Length As Long, ByRef Position As SourcePosition, ByVal Kind As Long, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Start As SourcePosition
    Dim Closing As Long
    Dim Value As Long
    Dim Decoded As Long
    Dim Closed As Boolean
    On Error GoTo InvalidStorage
    Start = Position
    Closing = 34
    If Kind = IdentifierToken Then Closing = 93
    Advance Source, Length, Position
    Do While Position.ByteOffset < Length
        If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
        Value = ByteAt(Source, Position.ByteOffset, Length)
        If Value = 13 Or Value = 10 Then Exit Do
        If Value = Closing Then
            Advance Source, Length, Position
            If ByteAt(Source, Position.ByteOffset, Length) <> Closing Then Closed = True: Exit Do
        End If
        If Kind = IdentifierToken Then
            If Value < 32 Or Value > 126 Then ScanQuoted = Reject(Diagnostic, UnsupportedForm, UnsupportedCharacter, Start): Exit Function
        End If
        Decoded = Decoded + 1
        Advance Source, Length, Position
        If Position.Utf16Offset - Start.Utf16Offset > 4096 Then ScanQuoted = Reject(Diagnostic, LimitExceeded, TokenTooLong, Start): Exit Function
    Loop
    If Closed = False Then ScanQuoted = Reject(Diagnostic, MalformedToken, UnterminatedQuote, Start): Exit Function
    If Kind = IdentifierToken Then
        If Decoded = 0 Or Decoded > 128 Then ScanQuoted = Reject(Diagnostic, LimitExceeded, IdentifierTooLong, Start): Exit Function
    End If
    ScanQuoted = True
    Exit Function
InvalidStorage:
    Err.Raise Err.Number
End Function

' Recognizes one digit in the requested lexical radix without interpreting numeric magnitude.
Private Function RadixDigit(ByVal Value As Long, ByVal Radix As Long) As Boolean
    On Error GoTo InvalidStorage
    Value = FoldAscii(Value)
    If Radix = 16 Then RadixDigit = Digit(Value) Or (Value >= 97 And Value <= 102): Exit Function
    If Radix = 8 Then RadixDigit = Value >= 48 And Value <= 55: Exit Function
    RadixDigit = Digit(Value)
    Exit Function
InvalidStorage:
    Err.Raise Err.Number
End Function

' Tells whether the & at Offset starts an octal number written without O (&17), as Visual Basic 6
' reads it: an octal digit follows, and the & does not touch a value before it, where it is a type
' character or joins two texts.
Private Function StartsOctal(ByRef Source() As Byte, ByVal Offset As Long, ByVal Length As Long, ByVal First As Long) As Boolean
    Dim Value As Long
    On Error GoTo InvalidStorage
    If ByteAt(Source, Offset, Length) <> 38 Then Exit Function
    Value = ByteAt(Source, Offset + 1, Length)
    If Value < 48 Or Value > 55 Then Exit Function
    If Offset > First Then
        Value = ByteAt(Source, Offset - 1, Length)
        If NameStart(Value) Or Digit(Value) Or Value = 34 Or Value = 41 Or Value = 93 Or Value = 38 Then Exit Function
    End If
    StartsOctal = True
    Exit Function
InvalidStorage:
    Err.Raise Err.Number
End Function

' Scans complete decimal, based and real spellings, retaining authoritative adjacent suffixes.
Private Function ScanNumber(ByRef Source() As Byte, ByVal Length As Long, ByRef Position As SourcePosition, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Start As SourcePosition
    Dim DigitsStart As Long
    Dim Value As Long
    Dim Radix As Long
    Radix = 10
    Dim RealNumber As Boolean
    On Error GoTo InvalidStorage
    Start = Position
    If ByteAt(Source, Position.ByteOffset, Length) = 38 Then
        ' &H and hexadecimal digits; &O and octal digits; or, as in Visual Basic 6, & and octal digits.
        Radix = 8
        Value = FoldAscii(ByteAt(Source, Position.ByteOffset + 1, Length))
        If Value = 104 Then Radix = 16
        Advance Source, Length, Position
        If Value = 104 Or Value = 111 Then Advance Source, Length, Position
    End If
    DigitsStart = Position.ByteOffset
    Do While RadixDigit(ByteAt(Source, Position.ByteOffset, Length), Radix)
        If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
        Advance Source, Length, Position
    Loop
    If Radix <> 10 And Position.ByteOffset = DigitsStart Then ScanNumber = Reject(Diagnostic, MalformedToken, MalformedNumber, Start): Exit Function
    If Radix = 10 Then
        If ByteAt(Source, Position.ByteOffset, Length) = 46 Then
            RealNumber = True
            Advance Source, Length, Position
            Do While Digit(ByteAt(Source, Position.ByteOffset, Length))
                If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
                Advance Source, Length, Position
            Loop
        End If
        If FoldAscii(ByteAt(Source, Position.ByteOffset, Length)) = 101 Then
            RealNumber = True
            Advance Source, Length, Position
            Value = ByteAt(Source, Position.ByteOffset, Length)
            If Value = 43 Or Value = 45 Then Advance Source, Length, Position
            DigitsStart = Position.ByteOffset
            Do While Digit(ByteAt(Source, Position.ByteOffset, Length))
                If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
                Advance Source, Length, Position
            Loop
            If DigitsStart = Position.ByteOffset Then ScanNumber = Reject(Diagnostic, MalformedToken, MalformedNumber, Start): Exit Function
        End If
    End If
    Value = FoldAscii(ByteAt(Source, Position.ByteOffset, Length))
    If (Value = 37 Or Value = 38) And Not RealNumber Then
        Advance Source, Length, Position
        If Value = 38 And ByteAt(Source, Position.ByteOffset, Length) = 38 Then Advance Source, Length, Position
    Else
        If Radix = 10 And (Value = 33 Or Value = 35 Or Value = 64) Then Advance Source, Length, Position
    End If
    Value = ByteAt(Source, Position.ByteOffset, Length)
    If NameStart(Value) Or Digit(Value) Then ScanNumber = Reject(Diagnostic, MalformedToken, MalformedNumber, Start): Exit Function
    ScanNumber = True
    Exit Function
InvalidStorage:
    Err.Raise Err.Number
End Function

' Recognizes admitted one-byte punctuation before longest-match pairs are consumed.
Private Function SymbolCharacter(ByVal Value As Long) As Boolean
    SymbolCharacter = Value = 40 Or Value = 41 Or Value = 43 Or Value = 45 Or Value = 42 Or Value = 47 Or Value = 92 Or Value = 94 Or Value = 38 Or Value = 61 Or Value = 60 Or Value = 62 Or Value = 46 Or Value = 44 Or Value = 58 Or Value = 59 Or Value = 37 Or Value = 33 Or Value = 64 Or Value = 35 Or Value = 36
End Function

' Recognizes the two contextual words that permit a following inline Rem comment.
Private Function InlineStatementWord(ByRef Source() As Byte, ByVal Start As Long, ByVal Count As Long, ByVal Length As Long) As Boolean
    Dim First As Long
    On Error GoTo InvalidStorage
    If Count <> 4 Then InlineStatementWord = False: Exit Function
    First = FoldAscii(ByteAt(Source, Start, Length))
    If First = 116 Then
        InlineStatementWord = FoldAscii(ByteAt(Source, Start + 1, Length)) = 104 And FoldAscii(ByteAt(Source, Start + 2, Length)) = 101 And FoldAscii(ByteAt(Source, Start + 3, Length)) = 110
    Else
        InlineStatementWord = First = 101 And FoldAscii(ByteAt(Source, Start + 1, Length)) = 108 And FoldAscii(ByteAt(Source, Start + 2, Length)) = 115 And FoldAscii(ByteAt(Source, Start + 3, Length)) = 101
    End If
    Exit Function
InvalidStorage:
    Err.Raise Err.Number
End Function

' Skips a UBE comment without consuming its physical newline.
Private Function SkipComment(ByRef Source() As Byte, ByVal Length As Long, ByRef Position As SourcePosition, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Value As Long
    On Error GoTo Failed
    Do While Position.ByteOffset < Length
        If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
        Value = ByteAt(Source, Position.ByteOffset, Length)
        If Value = 13 Or Value = 10 Then Exit Do
        Advance Source, Length, Position
    Loop
    SkipComment = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Shared explicit-continuation recognition; the caller decides whether EOF is an error.
Private Function ContinuedLine(ByRef Source() As Byte, ByVal Length As Long, ByRef Position As SourcePosition, ByRef Finish As SourcePosition, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Value As Long
    On Error GoTo Failed
    Finish = Position
    If ByteAt(Source, Position.ByteOffset, Length) <> 95 Or Position.ByteOffset = 0 Then Exit Function
    If Not Horizontal(ByteAt(Source, Position.ByteOffset - 1, Length)) Then Exit Function
    Advance Source, Length, Finish
    Do While Horizontal(ByteAt(Source, Finish.ByteOffset, Length))
        If Not Checkpoint(Diagnostic, Finish, Work) Then Exit Function
        Advance Source, Length, Finish
    Loop
    Value = ByteAt(Source, Finish.ByteOffset, Length)
    If Value = 39 Or RemAt(Source, Finish.ByteOffset, Length) Then
        If Not SkipComment(Source, Length, Finish, Diagnostic) Then Exit Function
    End If
    Value = ByteAt(Source, Finish.ByteOffset, Length)
    If Value = 13 Or Value = 10 Then
        AdvanceNewline Source, Length, Finish
        ContinuedLine = True
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Validates immutable source once before walking its logical lines.
Public Function TryBeginSource(ByRef Source() As Byte, ByRef Position As SourcePosition, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Initial As SourcePosition
    On Error GoTo Failed
    Diagnostic.Code = 0
    Diagnostic.Reason = 0
    Diagnostic.ByteOffset = 0
    Diagnostic.Utf16Offset = 1
    Diagnostic.Line = 1
    Diagnostic.Column = 1
    If Not ValidateSource(Source, BufferPrimitives.ByteStorageLength(Source), Initial, Diagnostic) Then Exit Function
    Position = Initial
    TryBeginSource = True
    Exit Function
Failed:
    TryBeginSource = Reject(Diagnostic, InternalFailure, PropagatedError, Initial)
End Function

' Tests only a complete physical delimiter, before comment or continuation processing.
Private Function AssemblyBoundary(ByRef Source() As Byte, ByVal Length As Long, ByRef Position As SourcePosition, ByVal Closing As Boolean, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Index As Long
    On Error GoTo Failed
    Index = Position.ByteOffset
    Do While Horizontal(ByteAt(Source, Index, Length))
        If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
        Index = Index + 1
    Loop
    If Closing Then
        If FoldAscii(ByteAt(Source, Index, Length)) <> 101 Or FoldAscii(ByteAt(Source, Index + 1, Length)) <> 110 Or FoldAscii(ByteAt(Source, Index + 2, Length)) <> 100 Then Exit Function
        Index = Index + 3
        If Not Horizontal(ByteAt(Source, Index, Length)) Then Exit Function
        Do While Horizontal(ByteAt(Source, Index, Length))
            If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
            Index = Index + 1
        Loop
    End If
    If FoldAscii(ByteAt(Source, Index, Length)) <> 97 Or FoldAscii(ByteAt(Source, Index + 1, Length)) <> 115 Or FoldAscii(ByteAt(Source, Index + 2, Length)) <> 109 Then Exit Function
    Index = Index + 3
    If ByteAt(Source, Index, Length) = 39 Then AssemblyBoundary = True: Exit Function
    If Horizontal(ByteAt(Source, Index, Length)) Then
        Do While Horizontal(ByteAt(Source, Index, Length))
            If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
            Index = Index + 1
        Loop
        If RemAt(Source, Index, Length) Then AssemblyBoundary = True: Exit Function
    End If
    AssemblyBoundary = ByteAt(Source, Index, Length) = 39 Or ByteAt(Source, Index, Length) = 13 Or ByteAt(Source, Index, Length) = 10 Or ByteAt(Source, Index, Length) = -1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Consumes an opaque assembly block, including its delimiter lines.
Private Function ReadAssembly(ByRef Source() As Byte, ByVal Length As Long, ByRef Position As SourcePosition, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Opening As SourcePosition
    Dim Closing As Boolean
    On Error GoTo Failed
    Opening = Position
    Do While Horizontal(ByteAt(Source, Opening.ByteOffset, Length))
        If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
        Advance Source, Length, Opening
    Loop
    If Not SkipComment(Source, Length, Position, Diagnostic) Then Exit Function
    If Position.ByteOffset < Length Then AdvanceNewline Source, Length, Position
    Do While Position.ByteOffset < Length
        If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
        Closing = AssemblyBoundary(Source, Length, Position, True, Diagnostic)
        If Not SkipComment(Source, Length, Position, Diagnostic) Then Exit Function
        If Position.ByteOffset < Length Then AdvanceNewline Source, Length, Position
        If Closing Then ReadAssembly = True: Exit Function
    Loop
    ReadAssembly = Reject(Diagnostic, MalformedToken, UnterminatedAssembly, Opening)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Finds logical boundaries without imposing ordinary token validity on inactive text.
Public Function TryReadLogicalLine(ByRef Source() As Byte, ByRef Position As SourcePosition, ByRef Span As SourceSpan, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Candidate As SourceSpan
    Dim Cursor As SourcePosition
    Dim Look As SourcePosition
    Dim Length As Long
    Dim Value As Long
    Dim Closing As Long
    Dim WordStart As Long
    Dim Depth As Long
    Dim StatementStart As Boolean
    StatementStart = True
    Dim MemberWord As Boolean
    On Error GoTo Failed
    Length = BufferPrimitives.ByteStorageLength(Source)
    If Position.ByteOffset < 0 Or Position.ByteOffset > Length Or Position.Line < 1 Or Position.Column < 1 Or Position.Utf16Offset < 1 Then TryReadLogicalLine = Reject(Diagnostic, MalformedToken, InvalidScanRange, Position): Exit Function
    If Position.ByteOffset < Length And Position.Column <> 1 Then TryReadLogicalLine = Reject(Diagnostic, MalformedToken, InvalidScanRange, Position): Exit Function
    Candidate.Start = Position
    Cursor = Position
    Candidate.Kind = EndSpan
    If Cursor.ByteOffset = Length Then GoTo Complete
    Candidate.Kind = LogicalLineSpan
    If AssemblyBoundary(Source, Length, Cursor, False, Diagnostic) Then
        Candidate.Kind = AssemblySpan
        If Not ReadAssembly(Source, Length, Cursor, Diagnostic) Then Exit Function
        GoTo Complete
    End If
    Do While Cursor.ByteOffset < Length
        If Not Checkpoint(Diagnostic, Cursor, Work) Then Exit Function
        Value = ByteAt(Source, Cursor.ByteOffset, Length)
        If Value = 13 Or Value = 10 Then
            AdvanceNewline Source, Length, Cursor
            Exit Do
        End If
        If Closing <> 0 Then
            Advance Source, Length, Cursor
            If Value = Closing Then
                If ByteAt(Source, Cursor.ByteOffset, Length) = Closing Then
                    Advance Source, Length, Cursor
                Else
                    Closing = 0
                End If
            End If
        ElseIf Horizontal(Value) Then
            Advance Source, Length, Cursor
        ElseIf Value = 39 Or (StatementStart And RemAt(Source, Cursor.ByteOffset, Length)) Then
            If Not SkipComment(Source, Length, Cursor, Diagnostic) Then Exit Function
        ElseIf ContinuedLine(Source, Length, Cursor, Look, Diagnostic) Then
            Cursor = Look
            ' Physical assembly boundaries remain opaque even after malformed continued text.
            If AssemblyBoundary(Source, Length, Cursor, False, Diagnostic) Then
                If Not ReadAssembly(Source, Length, Cursor, Diagnostic) Then Exit Function
                Exit Do
            End If
        ElseIf Value = 34 Or Value = 91 Or Value = 35 Then
            Closing = Value
            If Value = 91 Then Closing = 93
            ' A leading # starts a directive rather than a date literal.
            If Value = 35 Then
                If StatementStart Or FollowsWordOrComma(Source, Cursor.ByteOffset, Length) Then Closing = 0
            End If
            StatementStart = False
            MemberWord = False
            Advance Source, Length, Cursor
        ElseIf NameStart(Value) Then
            WordStart = Cursor.ByteOffset
            Do
                If Not Checkpoint(Diagnostic, Cursor, Work) Then Exit Function
                Advance Source, Length, Cursor
            Loop While NameStart(ByteAt(Source, Cursor.ByteOffset, Length)) Or Digit(ByteAt(Source, Cursor.ByteOffset, Length))
            StatementStart = Not MemberWord And InlineStatementWord(Source, WordStart, Cursor.ByteOffset - WordStart, Length)
            MemberWord = False
        ElseIf StatementStart And Digit(Value) Then
            Do
                If Not Checkpoint(Diagnostic, Cursor, Work) Then Exit Function
                Advance Source, Length, Cursor
            Loop While Digit(ByteAt(Source, Cursor.ByteOffset, Length))
            StatementStart = Depth = 0
        Else
            If Value = 40 Then Depth = Depth + 1
            If Value = 41 And Depth > 0 Then Depth = Depth - 1
            StatementStart = Value = 58 And Depth = 0
            MemberWord = Value = 46 Or Value = 33
            Advance Source, Length, Cursor
        End If
    Loop
Complete:
    If Diagnostic.Code <> 0 Then Exit Function
    Candidate.Finish = Cursor
    Position = Cursor
    Span = Candidate
    TryReadLogicalLine = True
    Exit Function
Failed:
    TryReadLogicalLine = Reject(Diagnostic, InternalFailure, PropagatedError, Position)
End Function

' Advances only across complete original scalars and physical newline sequences.
Private Function ReachPosition(ByRef Source() As Byte, ByVal Length As Long, ByVal Offset As Long, ByRef Position As SourcePosition, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Value As Long
    On Error GoTo Failed
    If Offset < Position.ByteOffset Or Offset > Length Then Exit Function
    Do While Position.ByteOffset < Offset
        If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
        Value = ByteAt(Source, Position.ByteOffset, Length)
        If Value = 13 Or Value = 10 Then
            AdvanceNewline Source, Length, Position
        Else
            Advance Source, Length, Position
        End If
    Loop
    ReachPosition = Position.ByteOffset = Offset
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

Private Function SamePosition(ByRef Left As SourcePosition, ByRef Right As SourcePosition) As Boolean
    SamePosition = Left.ByteOffset = Right.ByteOffset And Left.Utf16Offset = Right.Utf16Offset And Left.Line = Right.Line And Left.Column = Right.Column
End Function

' Selection comes from logical-line walking; reject stale or forged coordinates before scanning.
Private Function ValidateSelection(ByRef Source() As Byte, ByVal Length As Long, ByRef Initial As SourcePosition, ByRef Selected() As SourceSpan, ByVal Count As Long, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Position As SourcePosition
    Dim Index As Long
    On Error GoTo Failed
    If Count < 0 Or Count > SpanLength(Selected) Then Exit Function
    Position = Initial
    Do While Index < Count
        If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
        If Selected(Index).Kind <> LogicalLineSpan And Selected(Index).Kind <> AssemblySpan Then Exit Function
        If Selected(Index).Start.Column <> 1 Then Exit Function
        If Selected(Index).Finish.ByteOffset <= Selected(Index).Start.ByteOffset Then Exit Function
        If Not ReachPosition(Source, Length, Selected(Index).Start.ByteOffset, Position, Diagnostic) Then Exit Function
        If Not SamePosition(Position, Selected(Index).Start) Then Exit Function
        If Not ReachPosition(Source, Length, Selected(Index).Finish.ByteOffset, Position, Diagnostic) Then Exit Function
        If Not SamePosition(Position, Selected(Index).Finish) Then Exit Function
        If Position.ByteOffset <> Length And Position.Column <> 1 Then Exit Function
        Index = Index + 1
    Loop
    ValidateSelection = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Original scanner entry point: its admission and diagnostics are unchanged.
Public Function TryScan(ByRef Source() As Byte, ByRef Tokens() As SourceToken, ByRef Count As Long, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Selected() As SourceSpan
    TryScan = ScanSource(Source, 0, -1, Selected, 0, False, Tokens, Count, Diagnostic)
End Function

' Scans an expression range with original coordinates and conventional newline/End tokens.
Public Function TryScanRange(ByRef Source() As Byte, ByVal ByteStart As Long, ByVal ByteFinish As Long, ByRef Tokens() As SourceToken, ByRef Count As Long, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Selected() As SourceSpan
    TryScanRange = ScanSource(Source, ByteStart, ByteFinish, Selected, 0, False, Tokens, Count, Diagnostic)
End Function

' Keeps selected complete logical spans and replaces all other text with blank lines.
Public Function TryScanSelected(ByRef Source() As Byte, ByRef Selected() As SourceSpan, ByVal SelectedCount As Long, ByRef Tokens() As SourceToken, ByRef Count As Long, ByRef Diagnostic As ScanDiagnostic) As Boolean
    TryScanSelected = ScanSource(Source, 0, -1, Selected, SelectedCount, True, Tokens, Count, Diagnostic)
End Function

' Scans within representable source coordinates; outputs publish only on success.
Private Function ScanSource(ByRef Source() As Byte, ByVal RangeStart As Long, ByVal RangeFinish As Long, ByRef Selected() As SourceSpan, ByVal SelectedCount As Long, ByVal Selection As Boolean, ByRef Tokens() As SourceToken, ByRef Count As Long, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Work As Long
    Dim Candidate() As SourceToken
    Dim CandidateCount As Long
    Dim Capacity As Long
    Dim Position As SourcePosition
    Dim Start As SourcePosition
    Dim Look As SourcePosition
    Dim Initial As SourcePosition
    Dim Length As Long
    Dim Value As Long
    Dim Following As Long
    Dim Kind As Long
    Dim Depth As Long
    Dim Index As Long
    Dim Previous As Long
    Dim Status As Boolean
    Dim StatementStart As Boolean
    StatementStart = True
    Dim NumericLabel As Boolean
    Dim MemberWord As Boolean
    Dim SelectionIndex As Long
    Dim ScanFinish As Long
    On Error GoTo InvalidStorage
    Position.Utf16Offset = 1
    Position.Line = 1
    Position.Column = 1
    Count = 0
    Diagnostic.Code = 0
    Diagnostic.Reason = 0
    Diagnostic.ByteOffset = 0
    Diagnostic.Utf16Offset = 1
    Diagnostic.Line = 1
    Diagnostic.Column = 1
    Length = BufferPrimitives.ByteStorageLength(Source)
    Status = ValidateSource(Source, Length, Initial, Diagnostic)
    If Status = False Then ScanSource = False: Exit Function
    Position = Initial
    If RangeFinish = -1 Then RangeFinish = Length
    If RangeStart = 0 Then RangeStart = Initial.ByteOffset
    If RangeStart < Initial.ByteOffset Or RangeFinish < RangeStart Or RangeFinish > Length Then ScanSource = Reject(Diagnostic, MalformedToken, InvalidScanRange, Initial): Exit Function
    If Not ReachPosition(Source, Length, RangeStart, Position, Diagnostic) Then ScanSource = Reject(Diagnostic, MalformedToken, InvalidScanRange, Initial): Exit Function
    If RangeFinish <> Length Then
        Look = Position
        If Not ReachPosition(Source, Length, RangeFinish, Look, Diagnostic) Then ScanSource = Reject(Diagnostic, MalformedToken, InvalidScanRange, Initial): Exit Function
    End If
    If Selection Then
        If Not ValidateSelection(Source, Length, Initial, Selected, SelectedCount, Diagnostic) Then ScanSource = Reject(Diagnostic, MalformedToken, InvalidScanRange, Initial): Exit Function
    End If
    Length = RangeFinish
    Do While Position.ByteOffset < Length
        If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
        Start = Position
        ScanFinish = Length
        If Selection Then
            Do While SelectionIndex < SelectedCount
                If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
                If Position.ByteOffset < Selected(SelectionIndex).Finish.ByteOffset Then Exit Do
                SelectionIndex = SelectionIndex + 1
            Loop
            Status = False
            If SelectionIndex < SelectedCount Then
                Status = Position.ByteOffset >= Selected(SelectionIndex).Start.ByteOffset
                If Status Then ScanFinish = Selected(SelectionIndex).Finish.ByteOffset
            End If
            If Not Status Then
                Value = ByteAt(Source, Position.ByteOffset, Length)
                If Value = 13 Or Value = 10 Then
                    AdvanceNewline Source, Length, Position
                    If Not AddToken(Candidate, CandidateCount, Capacity, NewlineToken, Start, Position, Diagnostic) Then Exit Function
                Else
                    Advance Source, Length, Position
                End If
                StatementStart = True
                Depth = 0
                GoTo NextPosition
            End If
        End If
        Value = ByteAt(Source, Position.ByteOffset, Length)
        If Horizontal(Value) Then
            Advance Source, Length, Position
            GoTo NextPosition
        End If
        If Value = 13 Or Value = 10 Then
            AdvanceNewline Source, Length, Position
            Status = AddToken(Candidate, CandidateCount, Capacity, NewlineToken, Start, Position, Diagnostic)
            If Status = False Then ScanSource = False: Exit Function
            StatementStart = True
            GoTo NextPosition
        End If
        If Value = 39 Or (StatementStart And RemAt(Source, Position.ByteOffset, Length)) Then
            If Not SkipComment(Source, ScanFinish, Position, Diagnostic) Then Exit Function
            GoTo NextPosition
        End If
        If Value = 95 And Position.ByteOffset > Initial.ByteOffset Then
            Previous = ByteAt(Source, Position.ByteOffset - 1, Length)
            If Horizontal(Previous) Then
                Status = ContinuedLine(Source, ScanFinish, Position, Look, Diagnostic)
                If Status Then
                    Position = Look
                    GoTo NextPosition
                End If
                If Look.ByteOffset = ScanFinish Then ScanSource = Reject(Diagnostic, MalformedToken, MalformedContinuation, Start): Exit Function
            End If
        End If
        Kind = SymbolToken
        If Value = 34 Or Value = 91 Then
            Kind = StringToken
            If Value = 91 Then Kind = IdentifierToken
            Status = ScanQuoted(Source, Length, Position, Kind, Diagnostic)
            If Status = False Then ScanSource = False: Exit Function
        Else
            If NameStart(Value) Then
                Kind = WordToken
                Do
                    If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
                    Advance Source, Length, Position
                    If Position.ByteOffset - Start.ByteOffset > 128 Then ScanSource = Reject(Diagnostic, LimitExceeded, IdentifierTooLong, Start): Exit Function
                    Following = ByteAt(Source, Position.ByteOffset, Length)
                Loop While NameStart(Following) Or Digit(Following)
                If Position.ByteOffset - Start.ByteOffset > 128 Then ScanSource = Reject(Diagnostic, LimitExceeded, IdentifierTooLong, Start): Exit Function
                If StatementStart And Position.ByteOffset - Start.ByteOffset = 3 Then
                    If FoldAscii(Value) = 97 And FoldAscii(ByteAt(Source, Start.ByteOffset + 1, Length)) = 115 And FoldAscii(ByteAt(Source, Start.ByteOffset + 2, Length)) = 109 Then ScanSource = Reject(Diagnostic, UnsupportedForm, InlineAssembly, Start): Exit Function
                End If
            Else
                Following = FoldAscii(ByteAt(Source, Position.ByteOffset + 1, Length))
                If Digit(Value) Or (Value = 46 And Digit(Following)) Or (Value = 38 And (Following = 104 Or Following = 111)) Or StartsOctal(Source, Position.ByteOffset, Length, Initial.ByteOffset) Then
                    Kind = NumberToken
                    Status = ScanNumber(Source, Length, Position, Diagnostic)
                    If Status = False Then ScanSource = False: Exit Function
                Else
                    If Value > 127 Then ScanSource = Reject(Diagnostic, UnsupportedForm, UnsupportedCharacter, Start): Exit Function
                    If Value = 35 Then
                        If CandidateCount = 0 Then ScanSource = Reject(Diagnostic, UnsupportedForm, UnsupportedCharacter, Start): Exit Function
                        ' After a word it is a type character or the sign before a file number, and after a comma
                        ' the sign before a file number. Anywhere else it would start a date literal.
                        If Candidate(CandidateCount - 1).Kind <> WordToken And Candidate(CandidateCount - 1).Kind <> IdentifierToken Then
                            If ByteAt(Source, Candidate(CandidateCount - 1).ByteStart, Length) <> 44 Then ScanSource = Reject(Diagnostic, UnsupportedForm, UnsupportedCharacter, Start): Exit Function
                        End If
                    End If
                    If Not SymbolCharacter(Value) Then ScanSource = Reject(Diagnostic, MalformedToken, InvalidCharacter, Start): Exit Function
                    Advance Source, Length, Position
                    Following = ByteAt(Source, Position.ByteOffset, Length)
                    If ((Value = 60 Or Value = 62 Or Value = 58) And Following = 61) Or (Value = 60 And Following = 62) Then Advance Source, Length, Position
                End If
            End If
        End If
        Status = AddToken(Candidate, CandidateCount, Capacity, Kind, Start, Position, Diagnostic)
        If Status = False Then ScanSource = False: Exit Function
        MemberWord = False
        If CandidateCount > 1 Then
            Previous = Candidate(CandidateCount - 2).ByteStart
            Following = ByteAt(Source, Previous, Length)
            MemberWord = Candidate(CandidateCount - 2).Kind = SymbolToken And Candidate(CandidateCount - 2).ByteLength = 1 And (Following = 46 Or Following = 33)
        End If
        NumericLabel = StatementStart And Kind = NumberToken And Depth = 0
        If NumericLabel Then
            Index = Start.ByteOffset
            Do While Index < Position.ByteOffset
                If Not Checkpoint(Diagnostic, Position, Work) Then Exit Function
                If Not Digit(ByteAt(Source, Index, Length)) Then NumericLabel = False
                Index = Index + 1
            Loop
        End If
        If Kind = SymbolToken Then
            If Value = 40 Then Depth = Depth + 1
            If Value = 41 Then Depth = Depth - 1
        End If
        StatementStart = NumericLabel Or (Value = 58 And Kind = SymbolToken And Position.ByteOffset - Start.ByteOffset = 1 And Depth = 0) Or (Kind = WordToken And Not MemberWord And InlineStatementWord(Source, Start.ByteOffset, Position.ByteOffset - Start.ByteOffset, Length))
NextPosition:
    Loop
    If Diagnostic.Code <> 0 Then Exit Function
    Kind = 0
    If CandidateCount > 0 Then Kind = Candidate(CandidateCount - 1).Kind
    If Kind <> NewlineToken Then
        Status = AddToken(Candidate, CandidateCount, Capacity, NewlineToken, Position, Position, Diagnostic)
        If Status = False Then ScanSource = False: Exit Function
    End If
    Status = AddToken(Candidate, CandidateCount, Capacity, EndToken, Position, Position, Diagnostic)
    If Status = False Then ScanSource = False: Exit Function
    Status = ResizeTokens(Candidate, CandidateCount, True)
    If Status = False Then ScanSource = Reject(Diagnostic, StorageFailure, TokenStorage, Position): Exit Function
    Status = CopyTokens(Tokens, Candidate)
    If Status = False Then ScanSource = Reject(Diagnostic, StorageFailure, TokenStorage, Position): Exit Function
    Count = CandidateCount
    ScanSource = True
    Exit Function
InvalidStorage:
    Count = 0
    Diagnostic.Code = InternalFailure
    Diagnostic.Reason = PropagatedError
    Diagnostic.ByteOffset = Position.ByteOffset
    Diagnostic.Utf16Offset = Position.Utf16Offset
    Diagnostic.Line = Position.Line
    Diagnostic.Column = Position.Column
    ScanSource = False
End Function

' Publishes a complete token sequence as an independent array value.
Private Intrinsic Function CopyTokens(ByRef Destination() As SourceToken, ByRef Source() As SourceToken) As Boolean
Attribute CopyTokens.UBE_Primitive = "Array.TryCopy"
End Function

' True when the byte before Offset, spaces and tabs skipped, ends a word or a number or is a closing
' bracket or a comma. A # there is a type character or the sign before a file number.
Private Function FollowsWordOrComma(ByRef Source() As Byte, ByVal Offset As Long, ByVal Length As Long) As Boolean
    Dim Value As Long
    Offset = Offset - 1
    Do While Offset >= 0
        Value = ByteAt(Source, Offset, Length)
        If Not Horizontal(Value) Then Exit Do
        Offset = Offset - 1
    Loop
    If Offset < 0 Then Exit Function
    FollowsWordOrComma = NameStart(Value) Or Digit(Value) Or Value = 93 Or Value = 44
End Function

' Reads one ASCII byte or the distinct end-of-input sentinel without indexing out of range.
Private Function ByteAt(ByRef Source() As Byte, ByVal Offset As Long, ByVal Length As Long) As Long
    On Error GoTo InvalidStorage
    If Offset < 0 Or Offset >= Length Then ByteAt = -1: Exit Function
    ByteAt = Source(Offset)
    Exit Function
InvalidStorage:
    Err.Raise Err.Number
End Function

' Folds only the explicitly admitted ASCII identifier alphabet.
Private Function FoldAscii(ByVal Value As Long) As Long
    FoldAscii = Value
    If Value >= 65 And Value <= 90 Then FoldAscii = Value + 32
End Function

' Recognizes an ASCII bare-name initial character.
Private Function NameStart(ByVal Value As Long) As Boolean
    NameStart = (Value >= 65 And Value <= 90) Or (Value >= 97 And Value <= 122) Or Value = 95
End Function

' Recognizes one decimal digit, excluding the negative end sentinel.
Private Function Digit(ByVal Value As Long) As Boolean
    Digit = Value >= 48 And Value <= 57
End Function

' Recognizes whitespace that can participate in explicit continuation syntax.
Private Function Horizontal(ByVal Value As Long) As Boolean
    Horizontal = Value = 32 Or Value = 9
End Function

' Recognizes Rem only with its required following whitespace or end boundary.
Private Function RemAt(ByRef Source() As Byte, ByVal Offset As Long, ByVal Length As Long) As Boolean
    Dim Value As Long
    On Error GoTo InvalidStorage
    If FoldAscii(ByteAt(Source, Offset, Length)) <> 114 Then RemAt = False: Exit Function
    If FoldAscii(ByteAt(Source, Offset + 1, Length)) <> 101 Then RemAt = False: Exit Function
    If FoldAscii(ByteAt(Source, Offset + 2, Length)) <> 109 Then RemAt = False: Exit Function
    Value = ByteAt(Source, Offset + 3, Length)
    RemAt = Horizontal(Value) Or Value = 13 Or Value = 10 Or Value = -1
    Exit Function
InvalidStorage:
    Err.Raise Err.Number
End Function

' Counts logical inspections, including loops that do not advance the source cursor.
Private Function Checkpoint(ByRef Diagnostic As ScanDiagnostic, ByRef Position As SourcePosition, ByRef Work As Long) As Boolean
    If Diagnostic.Code <> 0 Then Exit Function
    If Work = 0 Then
        If ThreadPrimitives.StopRequested() Then Checkpoint = Reject(Diagnostic, Cancelled, 0, Position): Exit Function
        Work = 256
    End If
    Work = Work - 1
    Checkpoint = True
End Function

' Records one deterministic numeric diagnostic without touching the caller's token array.
Private Function Reject(ByRef Diagnostic As ScanDiagnostic, ByVal Code As Long, ByVal Reason As Long, ByRef Position As SourcePosition) As Boolean
    If Diagnostic.Code <> 0 Then Exit Function
    Diagnostic.Code = Code
    Diagnostic.Reason = Reason
    Diagnostic.ByteOffset = Position.ByteOffset
    Diagnostic.Utf16Offset = Position.Utf16Offset
    Diagnostic.Line = Position.Line
    Diagnostic.Column = Position.Column
    Reject = False
End Function

' Advances one prevalidated non-newline scalar while retaining UTF-16 physical columns.
Private Sub Advance(ByRef Source() As Byte, ByVal Length As Long, ByRef Position As SourcePosition)
    Dim ByteWidth As Long
    Dim Units As Long
    Dim Status As Boolean
    On Error GoTo InvalidStorage
    Status = Utf8.TrySequenceWidth(Source, Position.ByteOffset, Length, ByteWidth, Units)
    If Status = False Then Err.Raise ErrorNumbers.InvalidProcedureCall
    Position.ByteOffset = Position.ByteOffset + ByteWidth
    Position.Utf16Offset = Position.Utf16Offset + Units
    Position.Column = Position.Column + Units
    Exit Sub
InvalidStorage:
    Err.Raise Err.Number
End Sub

' Consumes a validated LF or CRLF as one physical line break.
Private Sub AdvanceNewline(ByRef Source() As Byte, ByVal Length As Long, ByRef Position As SourcePosition)
    Dim ByteWidth As Long
    ByteWidth = 1
    On Error GoTo InvalidStorage
    If ByteAt(Source, Position.ByteOffset, Length) = 13 Then ByteWidth = 2
    Position.ByteOffset = Position.ByteOffset + ByteWidth
    Position.Utf16Offset = Position.Utf16Offset + ByteWidth
    Position.Line = Position.Line + 1
    Position.Column = 1
    Exit Sub
InvalidStorage:
    Err.Raise Err.Number
End Sub

' Validates all bytes, including ignored comments and quoted text, before tokenization.
Private Function ValidateSource(ByRef Source() As Byte, ByVal Length As Long, ByRef Initial As SourcePosition, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Position As SourcePosition
    Dim Value As Long
    Dim ByteWidth As Long
    Dim Units As Long
    Dim Status As Boolean
    Dim Work As Long
    On Error GoTo InvalidStorage
    Initial.ByteOffset = 0
    Initial.Utf16Offset = 1
    Initial.Line = 1
    Initial.Column = 1
    Position = Initial
    If ThreadPrimitives.StopRequested() Then ValidateSource = Reject(Diagnostic, Cancelled, 0, Position): Exit Function
    If Length = 2147483647 Then ValidateSource = Reject(Diagnostic, LimitExceeded, SourceTooLong, Initial): Exit Function
    If ByteAt(Source, 0, Length) = 239 And ByteAt(Source, 1, Length) = 187 And ByteAt(Source, 2, Length) = 191 Then Initial.ByteOffset = 3
    Position = Initial
    Do While Position.ByteOffset < Length
        If Work = 256 Then
            Work = 0
            If ThreadPrimitives.StopRequested() Then ValidateSource = Reject(Diagnostic, Cancelled, 0, Position): Exit Function
        End If
        Work = Work + 1
        Value = ByteAt(Source, Position.ByteOffset, Length)
        Status = Utf8.TrySequenceWidth(Source, Position.ByteOffset, Length, ByteWidth, Units)
        If Status = False Then ValidateSource = Reject(Diagnostic, InvalidText, InvalidUtf8, Position): Exit Function
        If Value = 127 Or (Value < 32 And Value <> 9 And Value <> 10 And Value <> 13) Then ValidateSource = Reject(Diagnostic, InvalidText, ControlCharacter, Position): Exit Function
        If Value = 13 Then
            If ByteAt(Source, Position.ByteOffset + 1, Length) <> 10 Then ValidateSource = Reject(Diagnostic, InvalidText, LoneCarriageReturn, Position): Exit Function
        End If
        If Value = 13 Or Value = 10 Then
            AdvanceNewline Source, Length, Position
        Else
            Position.ByteOffset = Position.ByteOffset + ByteWidth
            Position.Utf16Offset = Position.Utf16Offset + Units
            Position.Column = Position.Column + Units
        End If
    Loop
    ValidateSource = True
    Exit Function
InvalidStorage:
    Err.Raise Err.Number
End Function

' Appends within fixed limits, retaining original byte spelling instead of allocating String text.
Private Function AddToken(ByRef Candidate() As SourceToken, ByRef Count As Long, ByRef Capacity As Long, ByVal Kind As Long, ByRef Start As SourcePosition, ByRef Finish As SourcePosition, ByRef Diagnostic As ScanDiagnostic) As Boolean
    Dim Status As Boolean
    Dim Token As SourceToken
    On Error GoTo InvalidStorage
    If Count = 2147483647 Then AddToken = Reject(Diagnostic, LimitExceeded, TooManyTokens, Start): Exit Function
    If Finish.Utf16Offset - Start.Utf16Offset > 4096 Then AddToken = Reject(Diagnostic, LimitExceeded, TokenTooLong, Start): Exit Function
    If Count = Capacity Then
        If Capacity = 0 Then
            Capacity = 32
        ElseIf Capacity > 1073741823 Then
            Capacity = 2147483647
        Else
            Capacity = Capacity + Capacity
        End If

        Status = ResizeTokens(Candidate, Capacity, True)
        If Status = False Then AddToken = Reject(Diagnostic, StorageFailure, TokenStorage, Start): Exit Function
    End If
    Token.Kind = Kind
    Token.ByteStart = Start.ByteOffset
    Token.ByteLength = Finish.ByteOffset - Start.ByteOffset
    Token.Line = Start.Line
    Token.Column = Start.Column
    Token.Utf16Start = Start.Utf16Offset
    Token.Utf16Length = Finish.Utf16Offset - Start.Utf16Offset
    Candidate(Count) = Token
    Count = Count + 1
    AddToken = True
    Exit Function
InvalidStorage:
    Err.Raise Err.Number
End Function
