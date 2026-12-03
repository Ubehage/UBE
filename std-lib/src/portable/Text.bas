Attribute VB_Name = "Text"
' Unicode text algorithms over immutable, precisely rooted UTF-8 storage.

' The largest values of Long and LongLong.
Private Const LongMaximum As Long = 2147483647
Private Const LongLongMaximum As LongLong = 9223372036854775807&&

' Counts Unicode scalar values, including embedded zero.
Public Function Length(ByRef Value As String) As LongLong
    On Error GoTo Failed
    Length = TextPrimitives.ScalarLength(Value)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Copies a logical byte span before validation, then publishes one complete value.
Public Function FromUtf8(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long) As String
    Dim Snapshot() As Byte
    Dim Capacity As Long
    Dim Position As Long
    Dim Scalar As Long
    Dim ByteWidth As Long
    Dim Scalars As LongLong
    Dim Candidate As LongLong
    Dim Failure As Long
    On Error GoTo Failed
    If Count < 0 Then Err.Raise ErrorNumbers.InvalidProcedureCall
    Capacity = BufferPrimitives.ByteStorageLength(Bytes)
    If Offset < 0 Or Offset > Capacity Then Err.Raise ErrorNumbers.SubscriptOutOfRange
    If Count > Capacity - Offset Then Err.Raise ErrorNumbers.SubscriptOutOfRange
    If Count = 0 Then Exit Function
    If Not BufferPrimitives.TryResizeBytes(Snapshot, Count, False) Then GoTo Failed
    If Not BufferPrimitives.CopyByteRange(Bytes, Offset, Snapshot, 0, Count) Then GoTo Failed
    Do While Position < Count
        If Not Utf8.TryDecodeScalar(Snapshot, Position, Count, Scalar, ByteWidth) Then Err.Raise ErrorNumbers.TypeMismatch
        Scalars = Scalars + 1
        Position = Position + ByteWidth
    Loop
    If Not TextPrimitives.TryCreate(Count, Scalars, Candidate) Then GoTo Failed
    Position = 0
    Do While Position < Count
        If Not TextPrimitives.TryWriteByte(Candidate, Position, Snapshot(Position)) Then GoTo Failed
        Position = Position + 1
    Loop
    If Not TextPrimitives.TryPublish(FromUtf8, Candidate) Then GoTo Failed
    Candidate = 0
    Exit Function
Failed:
    Failure = Err.Number
    Call TextPrimitives.TryAbandon(Candidate)
    Err.Raise Failure
End Function

' Publishes an independent zero-based byte array only after complete copying.
Public Sub ToUtf8(ByRef Value As String, ByRef Result() As Byte)
    Dim Snapshot As String
    Dim Bytes() As Byte
    Dim Size As LongLong
    Dim Count As Long
    Dim Position As Long
    Dim Code As Byte
    On Error GoTo Failed
    Snapshot = Value
    Size = TextPrimitives.ByteLength(Snapshot)
    If Size > LongMaximum Then Err.Raise ErrorNumbers.OutOfMemory
    Count = Size
    If Not BufferPrimitives.TryResizeBytes(Bytes, Count, False) Then Err.Raise Err.Number
    Do While Position < Count
        If Not TextPrimitives.TryReadByte(Snapshot, Position, Code) Then Err.Raise Err.Number
        Bytes(Position) = Code
        Position = Position + 1
    Loop
    If Not BufferPrimitives.TryMoveBytes(Result, Bytes) Then Err.Raise Err.Number
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Compiler-selected concatenation keeps both input values rooted throughout construction.
Public Function Concat(ByVal Left As String, ByVal Right As String) As String
    Dim LeftBytes As LongLong
    Dim RightBytes As LongLong
    Dim Scalars As LongLong
    Dim Candidate As LongLong
    Dim Position As LongLong
    Dim Code As Byte
    Dim Failure As Long
    On Error GoTo Failed
    LeftBytes = TextPrimitives.ByteLength(Left)
    RightBytes = TextPrimitives.ByteLength(Right)
    If LeftBytes > LongLongMaximum - RightBytes Then Err.Raise ErrorNumbers.OutOfMemory
    Scalars = TextPrimitives.ScalarLength(Left) + TextPrimitives.ScalarLength(Right)
    If Not TextPrimitives.TryCreate(LeftBytes + RightBytes, Scalars, Candidate) Then GoTo Failed
    Do While Position < LeftBytes
        If Not TextPrimitives.TryReadByte(Left, Position, Code) Then GoTo Failed
        If Not TextPrimitives.TryWriteByte(Candidate, Position, Code) Then GoTo Failed
        Position = Position + 1
    Loop
    Position = 0
    Do While Position < RightBytes
        If Not TextPrimitives.TryReadByte(Right, Position, Code) Then GoTo Failed
        If Not TextPrimitives.TryWriteByte(Candidate, LeftBytes + Position, Code) Then GoTo Failed
        Position = Position + 1
    Loop
    If Not TextPrimitives.TryPublish(Concat, Candidate) Then GoTo Failed
    Candidate = 0
    Exit Function
Failed:
    Failure = Err.Number
    Call TextPrimitives.TryAbandon(Candidate)
    Err.Raise Failure
End Function

' Canonical UTF-8 byte order is Unicode scalar order; prefix length breaks ties.
Public Function CompareBinary(ByVal Left As String, ByVal Right As String) As Long
    Dim LeftBytes As LongLong
    Dim RightBytes As LongLong
    Dim Position As LongLong
    Dim LeftCode As Byte
    Dim RightCode As Byte
    On Error GoTo Failed
    LeftBytes = TextPrimitives.ByteLength(Left)
    RightBytes = TextPrimitives.ByteLength(Right)
    Do While Position < LeftBytes And Position < RightBytes
        If Not TextPrimitives.TryReadByte(Left, Position, LeftCode) Then Err.Raise Err.Number
        If Not TextPrimitives.TryReadByte(Right, Position, RightCode) Then Err.Raise Err.Number
        If LeftCode < RightCode Then CompareBinary = -1: Exit Function
        If LeftCode > RightCode Then CompareBinary = 1: Exit Function
        Position = Position + 1
    Loop
    If LeftBytes < RightBytes Then CompareBinary = -1
    If LeftBytes > RightBytes Then CompareBinary = 1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Formats the exact admitted integer value without locale or floating point.
Public Function FromInteger(ByVal Value As LongLong) As String
    Dim Bytes(0 To 19) As Byte
    Dim Used As Long
    On Error GoTo Failed
    If Not ByteText.TryAppendInteger(Bytes, Used, Value) Then Err.Raise Err.Number
    FromInteger = FromUtf8(Bytes, 0, Used)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Formats typed IEEE bits with the shared invariant round-trip algorithm.
Public Function FromFloating(ByVal Bits As LongLong, ByVal BitWidth As Long) As String
    Dim Bytes(0 To 47) As Byte
    Dim Used As Long
    On Error GoTo Failed
    If Not BinaryFloatText.TryAppend(Bytes, Used, Bits, BitWidth) Then Err.Raise Err.Number
    FromFloating = FromUtf8(Bytes, 0, Used)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Gives a sign of the user's regional settings as a Unicode scalar value: the decimal sign when
' Which is 0 and the sign that groups digits when it is 1. False, with Sign left as it was, when
' the system does not tell.
Private Intrinsic Function TryLocaleSign(ByVal Which As Long, ByRef Sign As Long) As Boolean
Attribute TryLocaleSign.UBE_Primitive = "System.TryLocaleSign"
End Function

' Builds a floating-point number as Visual Basic writes it, with the given decimal sign, which is a
' Unicode scalar value. A number below 1 gets a zero before the sign when LeadingZero is set.
Private Function WithDecimalSign(ByVal Bits As LongLong, ByVal BitWidth As Long, ByVal Sign As Long, ByVal LeadingZero As Boolean) As String
    Dim Bytes(0 To 47) As Byte
    Dim Mark(0 To 3) As Byte
    Dim Used As Long
    Dim Index As Long
    Dim MarkBytes As Long
    Dim At As Long
    On Error GoTo Failed
    If Not BinaryFloatText.TryAppendShown(Bytes, Used, Bits, BitWidth, LeadingZero) Then Err.Raise Err.Number
    At = -1
    If Sign <> CharacterCodes.Period Then
        Do While Index < Used
            If Bytes(Index) = CharacterCodes.Period Then At = Index
            Index = Index + 1
        Loop
    End If
    If At < 0 Then
        WithDecimalSign = FromUtf8(Bytes, 0, Used)
        Exit Function
    End If
    If Not Utf8.TryEncodeScalar(Sign, Mark, 0, MarkBytes) Then Err.Raise ErrorNumbers.InvalidProcedureCall
    WithDecimalSign = Concat(Concat(FromUtf8(Bytes, 0, At), FromUtf8(Mark, 0, MarkBytes)), FromUtf8(Bytes, At + 1, Used - At - 1))
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A floating-point number as text, as Visual Basic gives it when the number is assigned to a
' String, joined to a text or printed: at most 15 digits (7 for a Single), the decimal sign of
' the system, and a zero before the sign of a number below 1. The compiler calls this for such a
' conversion.
Public Function ShownFloating(ByVal Bits As LongLong, ByVal BitWidth As Long) As String
    Dim Sign As Long
    On Error GoTo Failed
    Sign = CharacterCodes.Period
    Call TryLocaleSign(0, Sign)
    ShownFloating = WithDecimalSign(Bits, BitWidth, Sign, True)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The same digits with a full stop whatever the system says and no zero before it: the form of
' Str and of Write #, without the space Str puts before a number that is not negative.
Public Function PlainFloating(ByVal Bits As LongLong, ByVal BitWidth As Long) As String
    On Error GoTo Failed
    PlainFloating = WithDecimalSign(Bits, BitWidth, CharacterCodes.Period, False)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Gives the signs a written number has in the user's regional settings, as Unicode scalar values:
' the sign before the decimals and the sign that groups digits. They are a full stop and a comma
' when the system does not tell.
Private Sub WrittenNumberSigns(ByRef DecimalSign As Long, ByRef GroupSign As Long)
    DecimalSign = CharacterCodes.Period
    GroupSign = CharacterCodes.Comma
    Call TryLocaleSign(0, DecimalSign)
    Call TryLocaleSign(1, GroupSign)
End Sub

' A text as a Single or a Double, as Visual Basic reads it when the text is given to such a
' variable: with the decimal sign of the system, and the rest as
' InvariantNumbers.TryParseWrittenFloating describes. The result is the IEEE bits of the number.
' The compiler calls this for such a conversion.
Public Function ToFloating(ByVal Value As String, ByVal BitWidth As Long) As LongLong
    Dim Bytes() As Byte
    Dim Bits As LongLong
    Dim DecimalSign As Long
    Dim GroupSign As Long
    On Error GoTo Failed
    Call ToUtf8(Value, Bytes)
    Call WrittenNumberSigns(DecimalSign, GroupSign)
    If Not InvariantNumbers.TryParseWrittenFloating(Bytes, 0, BufferPrimitives.ByteStorageLength(Bytes), DecimalSign, GroupSign, BitWidth, Bits) Then Err.Raise Err.Number
    ToFloating = Bits
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Uses the language's invariant Boolean words.
Public Function FromBoolean(ByVal Value As Boolean) As String
    Dim Bytes(0 To 4) As Byte
    Dim Used As Long
    On Error GoTo Failed
    If Not ByteText.TryAppendBoolean(Bytes, Used, Value) Then Err.Raise Err.Number
    FromBoolean = FromUtf8(Bytes, 0, Used)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A text as a whole number from Minimum to Maximum, as Visual Basic reads it when the text is
' given to a whole-number variable. The compiler calls this for such a conversion.
Public Function ToInteger(ByVal Value As String, ByVal Minimum As LongLong, ByVal Maximum As LongLong) As LongLong
    Dim Bytes() As Byte
    Dim Result As LongLong
    Dim DecimalSign As Long
    Dim GroupSign As Long
    On Error GoTo Failed
    Call ToUtf8(Value, Bytes)
    Call WrittenNumberSigns(DecimalSign, GroupSign)
    If Not InvariantNumbers.TryParseWrittenInteger(Bytes, 0, BufferPrimitives.ByteStorageLength(Bytes), DecimalSign, GroupSign, Minimum, Maximum, Result) Then Err.Raise Err.Number
    ToInteger = Result
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A text as a Boolean, as Visual Basic reads it when the text is given to a Boolean variable: the
' words True and False, or a number, which is True unless it is zero. The compiler calls this for
' such a conversion.
Public Function ToBoolean(ByVal Value As String) As Boolean
    Dim Bytes() As Byte
    Dim Result As Boolean
    Dim DecimalSign As Long
    Dim GroupSign As Long
    On Error GoTo Failed
    Call ToUtf8(Value, Bytes)
    Call WrittenNumberSigns(DecimalSign, GroupSign)
    If Not InvariantNumbers.TryParseWrittenBoolean(Bytes, 0, BufferPrimitives.ByteStorageLength(Bytes), DecimalSign, GroupSign, Result) Then Err.Raise Err.Number
    ToBoolean = Result
    Exit Function
Failed:
    Err.Raise Err.Number
End Function
