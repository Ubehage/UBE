Attribute VB_Name = "NumberedFiles"
' The files a program opens by number, as the Open, Close, Line Input #, Print #, Write #, Input #,
' Get, Put and Seek statements of Visual Basic do. The compiler turns each of those statements into a call of a procedure of this module.
' The runtime keeps which number names which file (FilePrimitives.TryExchangeNumber) and one state
' cell for each number (FilePrimitives.TryExchangeNumberState), where this module keeps what the
' number is open for and how many characters stand on the line being written. So this module keeps nothing between calls itself and
' every thread of a program sees the same numbers.
'
' A procedure without a handler skips a statement that fails, so each procedure here that calls one
' that can fail has a handler that passes the error on.

' The largest value of Long.
Private Const LongMaximum As Long = 2147483647

' The highest file number.
Private Const HighestNumber As Long = 512

' The highest number FreeFile gives.
Private Const HighestFreeNumber As Long = 255

' How many bytes one read asks for.
Private Const BlockBytes As Long = 512

' The byte that ends a text file where it stands (Ctrl-Z), and the two bytes that end a line.
Private Const EndOfText As Long = 26
Private Const CarriageReturn As Long = 13
Private Const LineFeed As Long = 10

' The marks around a text and between the values that Write # writes and Input # reads.
Private Const QuotationMark As Long = 34
Private Const Comma As Long = 44

' The width of a print zone: a comma in Print # goes to the next column that is a multiple of it.
Private Const ZoneWidth As Long = 14

' What a file is opened for.
Private Const ForInput As Long = 0
Private Const ForOutput As Long = 1
Private Const ForAppend As Long = 2
Private Const ForBinary As Long = 3
Private Const ForBinaryRead As Long = 4
Private Const ForBinaryWrite As Long = 5
Private Const ForRandom As Long = 6

' The state cell of a number holds what it is open for, times this, and below that the column of
' the line being written or, for a Random file, the length of a record.
Private Const StateUnit As Long = 16777216

' The length of a record of a Random file that is opened without one.
Private Const DefaultRecordLength As Long = 128

' The most bytes one read or write asks the runtime for.
Private Const ChunkBytes As Long = 32768

' Loc counts a file open for Input, Output or Append in blocks of this many bytes.
Private Const SequentialBlock As Long = 128

' Returns the file token bound to an open number. A number that is not open is error 52.
Private Function TokenOf(ByVal Number As Long) As Long
    Dim Found As Long
    If Number < 1 Or Number > HighestNumber Then Err.Raise ErrorNumbers.BadFileNameOrNumber
    If FilePrimitives.TryExchangeNumber(Number, 0, 0, Found) Then Err.Raise ErrorNumbers.BadFileNameOrNumber
    TokenOf = Found
End Function

' Chooses the error for a path that could not be opened for reading: 53 when the file is missing
' from a folder that exists, 76 when the folder is missing, and 75 for a folder or anything else.
Private Function OpenError(ByRef Path() As Byte) As Long
    Dim Folder() As Byte
    Dim Kind As Long
    Dim Failure As Long
    Dim Last As Long
    Dim Index As Long
    Dim Count As Long
    OpenError = ErrorNumbers.PathFileAccessError
    If Not PathPrimitives.TryKind(Path, Kind, Failure) Then Exit Function
    If Kind <> 0 Then Exit Function
    OpenError = ErrorNumbers.FileNotFound
    Count = BufferPrimitives.ByteStorageLength(Path)
    Last = -1
    Do While Index < Count
        If Path(Index) = 92 Or Path(Index) = 47 Then Last = Index
        Index = Index + 1
    Loop
    If Last < 0 Then Exit Function
    If Not BufferPrimitives.TryResizeBytes(Folder, Last + 1, False) Then Exit Function
    If Not BufferPrimitives.CopyByteRange(Path, 0, Folder, 0, Last + 1) Then Exit Function
    If Not PathPrimitives.TryKind(Folder, Kind, Failure) Then Exit Function
    If Kind <> 2 Then OpenError = ErrorNumbers.PathNotFound
End Function

' Opens Path on Number for reading (ForInput), for writing from empty (ForOutput), for writing after
' what the file holds (ForAppend), or for reading and writing at any place (the others). Payload is
' the length of a record of a Random file and zero otherwise. The number must be free (error 55) and from 1 to 512 (error 52);
' it is looked at before the path. A file that is open in a way that does not allow this is error 55.
Private Sub OpenOn(ByVal Path As String, ByVal Number As Long, ByVal Purpose As Long, ByVal Payload As Long)
    Dim Bytes() As Byte
    Dim Token As Long
    Dim Length As Long
    Dim Failure As Long
    Dim Found As Long
    Dim Problem As Long
    Dim Keep As Long
    Dim Opened As Boolean
    On Error GoTo Failed
    If Number < 1 Or Number > HighestNumber Then Err.Raise ErrorNumbers.BadFileNameOrNumber
    If Not FilePrimitives.TryExchangeNumber(Number, 0, 0, Found) Then Err.Raise ErrorNumbers.FileAlreadyOpen
    Text.ToUtf8 Path, Bytes
    If BufferPrimitives.ByteStorageLength(Bytes) = 0 Then Err.Raise ErrorNumbers.PathFileAccessError
    If Purpose = ForBinaryRead Then
        ' A file that is not there is made first, as Visual Basic makes it.
        If OpenError(Bytes) = ErrorNumbers.FileNotFound Then
            If FilePrimitives.TryOpenForWriting(Bytes, 1, Token, Failure) Then Call FilePrimitives.TryClose(Token, Failure)
            Token = 0
        End If
    End If
    If Purpose = ForInput Or Purpose = ForBinaryRead Then
        Opened = FilePrimitives.TryOpen(Bytes, LongMaximum, Token, Length, Failure)
    Else
        If Purpose = ForAppend Or Purpose = ForBinaryWrite Then Keep = 1
        If Purpose = ForBinary Or Purpose = ForRandom Then Keep = 2
        Opened = FilePrimitives.TryOpenForWriting(Bytes, Keep, Token, Failure)
    End If
    If Not Opened Then
        Problem = ErrorNumbers.BadFileNameOrNumber
        If Failure <> FileFailures.InvalidPath Then
            Problem = OpenError(Bytes)
            ' A file that is not there is made when it is opened for writing, so something else failed.
            If Purpose <> ForInput And Problem = ErrorNumbers.FileNotFound Then Problem = ErrorNumbers.PathFileAccessError
        End If
        If Failure = FileFailures.FileInUse Then Problem = ErrorNumbers.FileAlreadyOpen
        If Failure = FileFailures.AllocationFailed Then Problem = ErrorNumbers.OutOfMemory
        Err.Raise Problem
    End If
    If Purpose = ForAppend Then
        If Not FilePrimitives.TryMove(Token, 0, 2, Length, Failure) Then
            Call FilePrimitives.TryClose(Token, Failure)
            Err.Raise ErrorNumbers.DeviceIOError
        End If
    End If
    ' Another thread may have taken the number since it was looked at.
    If Not FilePrimitives.TryExchangeNumber(Number, 0, Token, Found) Then
        Call FilePrimitives.TryClose(Token, Failure)
        Err.Raise ErrorNumbers.FileAlreadyOpen
    End If
    SetState Number, Purpose * StateUnit + Payload
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Input As #Number.
Public Sub OpenInput(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForInput, 0
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Output As #Number. The file is made when it is not there and emptied when it is.
Public Sub OpenOutput(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForOutput, 0
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Append As #Number. The file is made when it is not there, and writing starts at its
' end.
Public Sub OpenAppend(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForAppend, 0
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Close #Number. A number that is not open is not an error, and neither is 0. A number below 0 or
' above 512 is error 52.
Public Sub CloseNumber(ByVal Number As Integer)
    Dim Wanted As Long
    Dim Token As Long
    Dim Found As Long
    Dim Failure As Long
    Wanted = Number
    If Wanted = 0 Then Exit Sub
    If Wanted < 0 Or Wanted > HighestNumber Then Err.Raise ErrorNumbers.BadFileNameOrNumber
    If FilePrimitives.TryExchangeNumber(Wanted, 0, 0, Token) Then Exit Sub
    ' Only the caller that frees the number closes the file.
    If Not FilePrimitives.TryExchangeNumber(Wanted, Token, 0, Found) Then Exit Sub
    If Not FilePrimitives.TryClose(Token, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
End Sub

' Close without a number: closes every open number.
Public Sub CloseAll()
    Dim Number As Long
    Number = 1
    Do While Number <= HighestNumber
        CloseNumber Number
        Number = Number + 1
    Loop
End Sub

' True when nothing more can be read from the number: its position is at the end of the file or at
' a Ctrl-Z byte, or the file is open for writing. For a Binary or a Random file it is True when the
' position is past the end of the file, which is where a Get that could not read all it asked for
' leaves it.
Public Function EOF(ByVal Number As Integer) As Boolean
    Dim One(0 To 0) As Byte
    Dim Token As Long
    Dim Position As Long
    Dim Moved As Long
    Dim Count As Long
    Dim Failure As Long
    On Error GoTo Failed
    Token = TokenOf(Number)
    If Not FilePrimitives.TryMove(Token, 0, 1, Position, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    If StateOf(Number) \ StateUnit >= ForBinary Then
        If Not FilePrimitives.TryLength(Token, Count, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
        EOF = Position > Count
        Exit Function
    End If
    If Not FilePrimitives.TryRead(Token, One, 0, 1, Count, Failure) Then
        ' A file open for writing has nothing to read.
        If Failure = FileFailures.InvalidToken Then EOF = True: Exit Function
        Err.Raise ErrorNumbers.DeviceIOError
    End If
    If Count = 0 Then EOF = True: Exit Function
    If One(0) = EndOfText Then EOF = True
    If Not FilePrimitives.TryMove(Token, Position, 0, Moved, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The length in bytes of the file open on the number.
Public Function LOF(ByVal Number As Integer) As Long
    Dim Token As Long
    Dim Length As Long
    Dim Failure As Long
    On Error GoTo Failed
    Token = TokenOf(Number)
    If Not FilePrimitives.TryLength(Token, Length, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    LOF = Length
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The lowest number from 1 to 255 that is not open. Error 67 when all of them are.
Public Function FreeFile() As Integer
    Dim Number As Long
    Dim Found As Long
    Number = 1
    Do While Number <= HighestFreeNumber
        If FilePrimitives.TryExchangeNumber(Number, 0, 0, Found) Then FreeFile = Number: Exit Function
        Number = Number + 1
    Loop
    Err.Raise ErrorNumbers.TooManyFiles
End Function

' Reads up to one block more from the file to the end of Buffer and adds what came to Used. False
' at the end of the file. A file open for writing is error 54.
Private Function Fill(ByVal Token As Long, ByRef Buffer() As Byte, ByRef Used As Long) As Boolean
    Dim Capacity As Long
    Dim Count As Long
    Dim Failure As Long
    Capacity = BufferPrimitives.ByteStorageLength(Buffer)
    If Capacity - Used < BlockBytes Then
        If Capacity > (LongMaximum - BlockBytes) \ 2 Then Err.Raise ErrorNumbers.OutOfMemory
        If Not BufferPrimitives.TryResizeBytes(Buffer, Capacity + Capacity + BlockBytes, True) Then Err.Raise ErrorNumbers.OutOfMemory
    End If
    If Not FilePrimitives.TryRead(Token, Buffer, Used, BlockBytes, Count, Failure) Then
        If Failure = FileFailures.InvalidToken Then Err.Raise ErrorNumbers.BadFileMode
        Err.Raise ErrorNumbers.DeviceIOError
    End If
    Used = Used + Count
    Fill = Count > 0
End Function

' Line Input #Number, Result. A line ends at a carriage return, with the line feed after it when
' there is one; a line feed alone is part of the line. The last line needs no end. A Ctrl-Z byte ends
' the file. Error 62 when nothing is left to read, and 54 when the file is open for writing. The
' file's bytes are read as UTF-8.
Public Sub ReadLine(ByVal Number As Integer, ByRef Result As String)
    Dim Buffer() As Byte
    Dim Value As String
    Dim Token As Long
    Dim Start As Long
    Dim Used As Long
    Dim Scan As Long
    Dim Size As Long
    Dim Consumed As Long
    Dim Position As Long
    Dim Failure As Long
    Dim More As Boolean
    On Error GoTo Failed
    Token = TokenOf(Number)
    If Not FilePrimitives.TryMove(Token, 0, 1, Start, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    Size = -1
    Do While Size < 0
        More = True
        If Scan = Used Then More = Fill(Token, Buffer, Used)
        If Not More Then
            Size = Used
            Consumed = Used
        ElseIf Buffer(Scan) = EndOfText Then
            Size = Scan
            Consumed = Scan
        ElseIf Buffer(Scan) = CarriageReturn Then
            Size = Scan
            Consumed = Scan + 1
            If Consumed = Used Then More = Fill(Token, Buffer, Used)
            If Consumed < Used Then
                If Buffer(Consumed) = LineFeed Then Consumed = Consumed + 1
            End If
        Else
            Scan = Scan + 1
        End If
    Loop
    ' The position goes back first, so that a failure below leaves the file where it was.
    If Not FilePrimitives.TryMove(Token, Start, 0, Position, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    If Consumed = 0 Then Err.Raise ErrorNumbers.InputPastEndOfFile
    If Size > 0 Then Value = Text.FromUtf8(Buffer, 0, Size)
    If Consumed > LongMaximum - Start Then Err.Raise ErrorNumbers.Overflow
    If Not FilePrimitives.TryMove(Token, Start + Consumed, 0, Position, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    Result = Value
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' The state cell of a number: what it is open for times StateUnit, and the column or the length of
' a record below that.
Private Function StateOf(ByVal Number As Long) As Long
    Dim Found As Long
    Call FilePrimitives.TryExchangeNumberState(Number, 0, 0, Found)
    StateOf = Found
End Function

' Gives the state cell of a number a new value.
Private Sub SetState(ByVal Number As Long, ByVal State As Long)
    Dim Found As Long
    Call FilePrimitives.TryExchangeNumberState(Number, StateOf(Number), State, Found)
End Sub

' How many characters stand on the line the number is writing.
Private Function ColumnOf(ByVal Number As Long) As Long
    ColumnOf = StateOf(Number) Mod StateUnit
End Function

' Records how many characters stand on the line the number is writing. A line longer than the
' cell can count stays at the highest count.
Private Sub SetColumn(ByVal Number As Long, ByVal Column As Long)
    Dim State As Long
    Dim Found As Long
    If Column >= StateUnit Then Column = StateUnit - 1
    State = StateOf(Number)
    Call FilePrimitives.TryExchangeNumberState(Number, State, (State \ StateUnit) * StateUnit + Column, Found)
End Sub

' Writes the first Count bytes of Bytes to the file, in parts the runtime accepts. Also with a Count
' of zero the file is asked, so that one that cannot be written is refused: error 54.
Private Sub SendBytes(ByVal Token As Long, ByRef Bytes() As Byte, ByVal Count As Long)
    Dim None(0 To 0) As Byte
    Dim Done As Long
    Dim Asked As Long
    Dim Written As Long
    Dim Failure As Long
    Dim Accepted As Boolean
    Do
        If Count = 0 Then
            Accepted = FilePrimitives.TryWrite(Token, None, 0, 0, Written, Failure)
        Else
            Asked = Count - Done
            If Asked > ChunkBytes Then Asked = ChunkBytes
            Accepted = FilePrimitives.TryWrite(Token, Bytes, Done, Asked, Written, Failure)
        End If
        If Not Accepted Then
            If Failure = FileFailures.InvalidToken Then Err.Raise ErrorNumbers.BadFileMode
            Err.Raise ErrorNumbers.DeviceIOError
        End If
        If Written = 0 And Count > 0 Then Err.Raise ErrorNumbers.DeviceIOError
        Done = Done + Written
    Loop While Done < Count
End Sub

' Writes the first Count bytes of Bytes to the number and counts the characters into its column; a
' carriage return starts the count again. A number that is not open is error 52, and
' one that is not open for Output or Append is error 54, also when Count is zero.
Private Sub WriteBytes(ByVal Number As Long, ByRef Bytes() As Byte, ByVal Count As Long)
    Dim Token As Long
    Dim Purpose As Long
    Dim Column As Long
    Dim Index As Long
    On Error GoTo Failed
    Token = TokenOf(Number)
    Purpose = StateOf(Number) \ StateUnit
    If Purpose <> ForOutput And Purpose <> ForAppend Then Err.Raise ErrorNumbers.BadFileMode
    SendBytes Token, Bytes, Count
    Column = ColumnOf(Number)
    Do While Index < Count
        If Bytes(Index) = CarriageReturn Then
            Column = 0
        ElseIf (Bytes(Index) And 192) <> 128 And Bytes(Index) <> LineFeed Then
            ' A line feed is not counted, and neither is a byte that continues a UTF-8 character.
            If Column < LongMaximum Then Column = Column + 1
        End If
        Index = Index + 1
    Loop
    SetColumn Number, Column
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Writes Count spaces to the number; none when Count is not above zero.
Private Sub WriteSpaces(ByVal Number As Long, ByVal Count As Long)
    Dim Bytes() As Byte
    Dim Index As Long
    On Error GoTo Failed
    If Count < 0 Then Count = 0
    If Count > 0 Then
        If Not BufferPrimitives.TryResizeBytes(Bytes, Count, False) Then Err.Raise ErrorNumbers.OutOfMemory
    End If
    Do While Index < Count
        Bytes(Index) = 32
        Index = Index + 1
    Loop
    WriteBytes Number, Bytes, Count
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' One value of a Print # list. A number is written with a space after it and, when it is not
' negative, a space before it. Text, True and False are written as they are, Null as that word, and
' a Variant that holds nothing as nothing. The text is written as UTF-8.
Public Sub PrintValue(ByVal Number As Integer, ByVal Value As Variant)
    Dim Bytes() As Byte
    Dim Shown As String
    Dim Kind As Long
    Dim Count As Long
    Dim Numeric As Boolean
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Value)
    If Kind = 1 Then
        Shown = "Null"
    ElseIf Kind <> 0 Then
        Shown = Value
    End If
    Text.ToUtf8 Shown, Bytes
    Count = BufferPrimitives.ByteStorageLength(Bytes)
    Numeric =(Kind >= 2 And Kind <= 6) Or Kind = 14 Or Kind = 17 Or Kind = 20
    If Numeric And Count > 0 Then
        If Bytes(0) <> 45 Then WriteSpaces Number, 1
    End If
    WriteBytes Number, Bytes, Count
    If Numeric Then WriteSpaces Number, 1
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' A comma of a Print # list: spaces up to the next print zone. Zones are 14 columns wide.
Public Sub PrintZone(ByVal Number As Integer)
    On Error GoTo Failed
    WriteSpaces Number, ZoneWidth - (ColumnOf(Number) Mod ZoneWidth)
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Spc(Count) of a Print # list: Count spaces.
Public Sub PrintSpaces(ByVal Number As Integer, ByVal Count As Integer)
    On Error GoTo Failed
    WriteSpaces Number, Count
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Tab(Column) of a Print # list: spaces up to the column, counted from 1. When the line is already
' past the column, a new line is started first.
Public Sub PrintColumn(ByVal Number As Integer, ByVal Column As Integer)
    Dim Wanted As Long
    Dim Current As Long
    On Error GoTo Failed
    Wanted = Column
    If Wanted < 1 Then Wanted = 1
    Current = ColumnOf(Number)
    If Current >= Wanted Then
        PrintLineEnd Number
        Current = 0
    End If
    WriteSpaces Number, Wanted - 1 - Current
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' The end of a Print # statement that does not end with a semicolon or a comma: a carriage return
' and a line feed.
Public Sub PrintLineEnd(ByVal Number As Integer)
    Dim Bytes(0 To 1) As Byte
    On Error GoTo Failed
    Bytes(0) = CarriageReturn
    Bytes(1) = LineFeed
    WriteBytes Number, Bytes, 2
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' A Print # statement that writes nothing (Print #1, ;): only the number is looked at.
Public Sub PrintNothing(ByVal Number As Integer)
    Dim Bytes() As Byte
    On Error GoTo Failed
    WriteBytes Number, Bytes, 0
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' One value of a Write # list. Text is written between quotation marks, with a quotation mark inside
' it written twice. A number is written with a full stop and without a zero before it, in the
' digits Visual Basic gives it (Text.PlainFloating). True and
' False are written as #TRUE# and #FALSE#, Null as #NULL#, and a Variant that holds nothing as
' nothing.
Public Sub WriteValue(ByVal Number As Integer, ByVal Value As Variant)
    Dim Bytes() As Byte
    Dim Quoted() As Byte
    Dim Shown As String
    Dim Kind As Long
    Dim Count As Long
    Dim Index As Long
    Dim Used As Long
    Dim Flag As Boolean
    Dim Amount As Double
    Dim Whole As LongLong
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Value)
    If Kind = 1 Then
        Shown = "#NULL#"
    ElseIf Kind = 11 Then
        Flag = Value
        Shown = "#FALSE#"
        If Flag Then Shown = "#TRUE#"
    ElseIf Kind = 4 Then
        ' A number that is not whole is written with a full stop whatever the system's sign is.
        Amount = Value
        Call FloatPrimitives.TryToBits(Amount, FloatFormats.SingleBitWidth, Whole)
        Shown = Text.PlainFloating(Whole, FloatFormats.SingleBitWidth)
    ElseIf Kind = 5 Then
        Amount = Value
        Call FloatPrimitives.TryToBits(Amount, FloatFormats.DoubleBitWidth, Whole)
        Shown = Text.PlainFloating(Whole, FloatFormats.DoubleBitWidth)
    ElseIf Kind <> 0 Then
        Shown = Value
    End If
    Text.ToUtf8 Shown, Bytes
    Count = BufferPrimitives.ByteStorageLength(Bytes)
    If Kind = 8 Then
        If Count > (LongMaximum - 2) \ 2 Then Err.Raise ErrorNumbers.OutOfMemory
        If Not BufferPrimitives.TryResizeBytes(Quoted, Count + Count + 2, False) Then Err.Raise ErrorNumbers.OutOfMemory
        Quoted(0) = QuotationMark
        Used = 1
        Do While Index < Count
            Quoted(Used) = Bytes(Index)
            Used = Used + 1
            If Bytes(Index) = QuotationMark Then
                Quoted(Used) = QuotationMark
                Used = Used + 1
            End If
            Index = Index + 1
        Loop
        Quoted(Used) = QuotationMark
        WriteBytes Number, Quoted, Used + 1
        Exit Sub
    End If
    WriteBytes Number, Bytes, Count
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' The comma between two values of a Write # list.
Public Sub WriteComma(ByVal Number As Integer)
    Dim Bytes(0 To 0) As Byte
    On Error GoTo Failed
    Bytes(0) = Comma
    WriteBytes Number, Bytes, 1
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' The byte at Index of what stands in the file from where reading began. More is read when Index is
' past what Buffer holds. -1 at the end of the file and at a Ctrl-Z byte.
Private Function ByteAt(ByVal Token As Long, ByRef Buffer() As Byte, ByRef Used As Long, ByVal Index As Long) As Long
    Dim More As Boolean
    On Error GoTo Failed
    ByteAt = -1
    Do While Index >= Used
        More = Fill(Token, Buffer, Used)
        If Not More Then Exit Function
    Loop
    If Buffer(Index) <> EndOfText Then ByteAt = Buffer(Index)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reads one field for Input # from the number and moves the file past it and the comma or line end
' after it. Field receives the bytes of the field and Size how many.
'
' A field of text (Numeric False) starts after spaces. When it starts with a quotation mark it ends
' at the next one, whatever stands between them; spaces after it are passed. Otherwise it ends at a
' comma or a carriage return, and spaces at its end are not part of it.
'
' A field of a number (Numeric True) starts after spaces and tabs and ends at a comma, a space, a
' tab or a line end; spaces and tabs after it are passed.
'
' Then one comma is passed, or one line end. Error 62 when nothing is left to read; the file is then
' left where it was.
Private Sub ReadField(ByVal Number As Long, ByVal Numeric As Boolean, ByRef Field() As Byte, ByRef Size As Long)
    Dim Buffer() As Byte
    Dim Token As Long
    Dim Start As Long
    Dim Used As Long
    Dim At As Long
    Dim First As Long
    Dim Last As Long
    Dim Value As Long
    Dim Position As Long
    Dim Failure As Long
    Dim Trimming As Boolean
    On Error GoTo Failed
    Token = TokenOf(Number)
    If Not FilePrimitives.TryMove(Token, 0, 1, Start, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    Value = ByteAt(Token, Buffer, Used, 0)
    If Value = -1 Then
        If Not FilePrimitives.TryMove(Token, Start, 0, Position, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
        Err.Raise ErrorNumbers.InputPastEndOfFile
    End If
    Do While Value = 32 Or (Numeric And Value = 9)
        At = At + 1
        Value = ByteAt(Token, Buffer, Used, At)
    Loop
    First = At
    If Numeric Then
        Do While Value <> -1 And Value <> Comma And Value <> 32 And Value <> 9 And Value <> CarriageReturn And Value <> LineFeed
            At = At + 1
            Value = ByteAt(Token, Buffer, Used, At)
        Loop
        Last = At
        Do While Value = 32 Or Value = 9
            At = At + 1
            Value = ByteAt(Token, Buffer, Used, At)
        Loop
    ElseIf Value = QuotationMark Then
        At = At + 1
        First = At
        Value = ByteAt(Token, Buffer, Used, At)
        Do While Value <> -1 And Value <> QuotationMark
            At = At + 1
            Value = ByteAt(Token, Buffer, Used, At)
        Loop
        Last = At
        If Value = QuotationMark Then
            At = At + 1
            Value = ByteAt(Token, Buffer, Used, At)
        End If
        Do While Value = 32
            At = At + 1
            Value = ByteAt(Token, Buffer, Used, At)
        Loop
    Else
        Do While Value <> -1 And Value <> Comma And Value <> CarriageReturn
            At = At + 1
            Value = ByteAt(Token, Buffer, Used, At)
        Loop
        Last = At
        Trimming = Last > First
        Do While Trimming
            Trimming = False
            If Buffer(Last - 1) = 32 Then
                Last = Last - 1
                Trimming = Last > First
            End If
        Loop
    End If
    If Value = Comma Then
        At = At + 1
    ElseIf Value = CarriageReturn Then
        At = At + 1
        If ByteAt(Token, Buffer, Used, At) = LineFeed Then At = At + 1
    ElseIf Numeric And Value = LineFeed Then
        At = At + 1
    End If
    Size = Last - First
    If Size > 0 Then
        If Not BufferPrimitives.TryResizeBytes(Field, Size, False) Then Err.Raise ErrorNumbers.OutOfMemory
        If Not BufferPrimitives.CopyByteRange(Buffer, First, Field, 0, Size) Then Err.Raise ErrorNumbers.OutOfMemory
    End If
    If At > LongMaximum - Start Then Err.Raise ErrorNumbers.Overflow
    If Not FilePrimitives.TryMove(Token, Start + At, 0, Position, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' The value of a digit byte in a base of up to 16, or -1 when the byte is no digit of that base.
Private Function DigitOf(ByVal Value As Long, ByVal Base As Long) As Long
    DigitOf = -1
    If Value >= 48 And Value <= 57 Then DigitOf = Value - 48
    If Value >= 65 And Value <= 70 Then DigitOf = Value - 55
    If Value >= 97 And Value <= 102 Then DigitOf = Value - 87
    If DigitOf >= Base Then DigitOf = -1
End Function

' The byte at Index of a field, or -1 past its end.
Private Function FieldByte(ByRef Field() As Byte, ByVal Size As Long, ByVal Index As Long) As Long
    FieldByte = -1
    If Index < Size Then FieldByte = Field(Index)
End Function

' The number a field of Input # starts with, as Val reads it: a sign, digits with a full stop among
' them, and an exponent after E or D; or &H and hexadecimal digits, or &O and octal digits. What
' follows the number is not looked at, and a field that starts with no number is zero. Found
' receives whether a number was there.
Private Function FieldNumber(ByRef Field() As Byte, ByVal Size As Long, ByRef Found As Boolean) As Double
    Dim Result As Double
    Dim Power As Double
    Dim At As Long
    Dim Digit As Long
    Dim Base As Long
    Dim Scale As Long
    Dim Exponent As Long
    Dim Mark As Long
    Dim Negative As Boolean
    Dim Lowers As Boolean
    Dim Fraction As Boolean
    Dim Reading As Boolean
    On Error GoTo Failed
    Found = False
    If FieldByte(Field, Size, 0) = 45 Then Negative = True: At = 1
    If FieldByte(Field, Size, 0) = 43 Then At = 1
    If FieldByte(Field, Size, At) = 38 Then
        Digit = FieldByte(Field, Size, At + 1)
        If Digit = 72 Or Digit = 104 Then Base = 16
        If Digit = 79 Or Digit = 111 Then Base = 8
        If Base = 0 Then Exit Function
        At = At + 2
        Digit = DigitOf(FieldByte(Field, Size, At), Base)
        Do While Digit >= 0
            Found = True
            Result = Result * Base + Digit
            At = At + 1
            Digit = DigitOf(FieldByte(Field, Size, At), Base)
        Loop
    Else
        Reading = True
        Do While Reading
            Digit = FieldByte(Field, Size, At)
            If Digit = 46 And Not Fraction Then
                Fraction = True
            ElseIf DigitOf(Digit, 10) >= 0 Then
                Found = True
                Result = Result * 10 + DigitOf(Digit, 10)
                If Fraction Then Scale = Scale + 1
            Else
                Reading = False
            End If
            If Reading Then At = At + 1
        Loop
        If Not Found Then Exit Function
        Digit = FieldByte(Field, Size, At)
        If Digit = 69 Or Digit = 101 Or Digit = 68 Or Digit = 100 Then
            Mark = At + 1
            If FieldByte(Field, Size, Mark) = 45 Then Lowers = True: Mark = Mark + 1
            If FieldByte(Field, Size, Mark) = 43 And Not Lowers Then Mark = Mark + 1
            Digit = DigitOf(FieldByte(Field, Size, Mark), 10)
            Do While Digit >= 0
                If Exponent < 100000 Then Exponent = Exponent * 10 + Digit
                Mark = Mark + 1
                Digit = DigitOf(FieldByte(Field, Size, Mark), 10)
            Loop
            If Lowers Then Exponent = -Exponent
        End If
        Exponent = Exponent - Scale
        ' Past these the result is zero or too large whatever the digits are.
        If Exponent < -700 Then Result = 0: Exponent = 0
        If Exponent > 700 And Result <> 0 Then Err.Raise ErrorNumbers.Overflow
        Power = 1
        Mark = Exponent
        If Mark < 0 Then Mark = -Mark
        Do While Mark > 0
            If Mark >= 22 Then
                ' Applied in steps, so that the power itself stays in range.
                If Exponent > 0 Then Result = Result * 1E+22
                If Exponent < 0 Then Result = Result / 1E+22
                Mark = Mark - 22
            Else
                Power = Power * 10
                Mark = Mark - 1
            End If
        Loop
        If Exponent > 0 Then Result = Result * Power
        If Exponent < 0 Then Result = Result / Power
    End If
    If Negative Then Result = -Result
    FieldNumber = Result
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether a field holds exactly the given word of capital letters between # signs, in
' capitals or not: 1 for #TRUE#, 0 for #FALSE#.
Private Function IsTruthWord(ByRef Field() As Byte, ByVal Size As Long, ByVal Truth As Long) As Boolean
    Dim Word As String
    Dim Bytes() As Byte
    Dim Count As Long
    Dim Index As Long
    Dim Value As Long
    On Error GoTo Failed
    Word = "#FALSE#"
    If Truth = 1 Then Word = "#TRUE#"
    Text.ToUtf8 Word, Bytes
    Count = BufferPrimitives.ByteStorageLength(Bytes)
    If Count <> Size Then Exit Function
    Do While Index < Count
        Value = Field(Index)
        If Value >= 97 And Value <= 122 Then Value = Value - 32
        If Value <> Bytes(Index) Then Exit Function
        Index = Index + 1
    Loop
    IsTruthWord = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Input #Number, variable: reads one field and returns the value for the variable. Sample is the
' variable as it is, which tells what kind of field to read. For a String the field is its text,
' read as UTF-8. For a number the result is the number the field starts with, and the assignment
' rounds it and refuses one that does not fit (error 6). For a Boolean, #TRUE# is True, #FALSE# is
' False, a field that starts with a number is error 6 and anything else is False. Error 62 when
' nothing is left to read, and 54 when the file is open for writing.
Public Function InputValue(ByVal Number As Integer, ByVal Sample As Variant) As Variant
    Dim Field() As Byte
    Dim Shown As String
    Dim Amount As Double
    Dim Kind As Long
    Dim Size As Long
    Dim Found As Boolean
    Dim Flag As Boolean
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Sample)
    If Kind = 8 Or Kind = 0 Or Kind = 1 Then
        ReadField Number, False, Field, Size
        If Size > 0 Then Shown = Text.FromUtf8(Field, 0, Size)
        InputValue = Shown
        Exit Function
    End If
    ReadField Number, True, Field, Size
    If Kind = 11 Then
        If IsTruthWord(Field, Size, 1) Then
            Flag = True
        ElseIf Not IsTruthWord(Field, Size, 0) Then
            Amount = FieldNumber(Field, Size, Found)
            If Found Then Err.Raise ErrorNumbers.Overflow
        End If
        InputValue = Flag
        Exit Function
    End If
    Amount = FieldNumber(Field, Size, Found)
    InputValue = Amount
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Open Path For Binary As #Number: the file can be read and written at any place. It is made when it
' is not there.
Public Sub OpenBinary(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForBinary, 0
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Binary Access Read As #Number. The file is made when it is not there.
Public Sub OpenBinaryRead(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForBinaryRead, 0
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Binary Access Write As #Number. The file is made when it is not there.
Public Sub OpenBinaryWrite(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForBinaryWrite, 0
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Random As #Number Len = RecordLength: a file of records of that many bytes. A length
' below 1 is error 5.
Public Sub OpenRandom(ByVal Path As String, ByVal Number As Integer, ByVal RecordLength As Integer)
    On Error GoTo Failed
    If RecordLength < 1 Then Err.Raise ErrorNumbers.InvalidProcedureCall
    OpenOn Path, Number, ForRandom, RecordLength
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Random As #Number without a length: records of 128 bytes.
Public Sub OpenRandomDefault(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForRandom, DefaultRecordLength
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Finds where a Get or a Put of the number begins and moves the file there. Returns the file token.
' Place is the position the statement gives, counted from 1, and is used when Given; without it the
' file stays where it is. In a Random file a position is a record. Start receives the place in bytes
' from the start of the file, and RecordLength the length of a record, zero in a Binary file.
' A position below 1 is error 63. A file open for Input, Output or Append is error 54, and a Binary
' file whose Access does not allow the statement is error 75.
Private Function PlaceFor(ByVal Number As Long, ByVal Place As Long, ByVal Given As Boolean, ByVal Writing As Boolean, ByRef Start As Long, ByRef RecordLength As Long) As Long
    Dim Token As Long
    Dim State As Long
    Dim Purpose As Long
    Dim Target As Long
    Dim Failure As Long
    Dim Moved As Boolean
    On Error GoTo Failed
    Token = TokenOf(Number)
    State = StateOf(Number)
    Purpose = State \ StateUnit
    If Purpose < ForBinary Then Err.Raise ErrorNumbers.BadFileMode
    If Writing And Purpose = ForBinaryRead Then Err.Raise ErrorNumbers.PathFileAccessError
    If Not Writing And Purpose = ForBinaryWrite Then Err.Raise ErrorNumbers.PathFileAccessError
    RecordLength = 0
    If Purpose = ForRandom Then RecordLength = State Mod StateUnit
    If Given Then
        If Place < 1 Then Err.Raise ErrorNumbers.BadRecordNumber
        Target = Place - 1
        If RecordLength > 0 Then
            If Target > LongMaximum \ RecordLength Then Err.Raise ErrorNumbers.BadRecordNumber
            Target = Target * RecordLength
        End If
        Moved = FilePrimitives.TryMove(Token, Target, 0, Start, Failure)
    Else
        Moved = FilePrimitives.TryMove(Token, 0, 1, Start, Failure)
    End If
    If Not Moved Then Err.Raise ErrorNumbers.DeviceIOError
    PlaceFor = Token
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Moves the file to where the statement after a Get or Put begins: past Size bytes in a Binary
' file, and to the next record in a Random file, whatever the record held.
Private Sub PlaceAfter(ByVal Token As Long, ByVal Start As Long, ByVal Size As Long, ByVal RecordLength As Long)
    Dim Position As Long
    Dim Failure As Long
    If RecordLength > 0 Then Size = RecordLength
    If Size > LongMaximum - Start Then Err.Raise ErrorNumbers.Overflow
    If Not FilePrimitives.TryMove(Token, Start + Size, 0, Position, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
End Sub

' Puts the lowest Count bytes of Bits into Bytes from First on, the lowest byte first.
Private Sub Spread(ByVal Bits As LongLong, ByRef Bytes() As Byte, ByVal First As Long, ByVal Count As Long)
    Dim Index As Long
    Dim Low As LongLong
    Do While Index < Count
        Low = Bits And 255
        Bytes(First + Index) = Low
        ' Taking the low byte away first makes the division exact for a negative number too.
        Bits = (Bits - Low) \ 256
        Index = Index + 1
    Loop
End Sub

' The number that Count bytes of Bytes from First on hold, the lowest byte first and the highest
' bit as the sign.
Private Function Gathered(ByRef Bytes() As Byte, ByVal First As Long, ByVal Count As Long) As LongLong
    Dim Result As LongLong
    Dim Index As Long
    Index = Count - 1
    Result = Bytes(First + Index)
    If Result >= 128 Then Result = Result - 256
    Do While Index > 0
        Index = Index - 1
        Result = Result * 256 + Bytes(First + Index)
    Loop
    Gathered = Result
End Function

' How many bytes a value of a kind takes in a file, or zero for text, whose length varies. A kind
' that Get and Put do not have is error 13.
Private Function SizeOfKind(ByVal Kind As Long) As Long
    If Kind = 17 Then SizeOfKind = 1
    If Kind = 2 Or Kind = 11 Then SizeOfKind = 2
    If Kind = 3 Or Kind = 4 Then SizeOfKind = 4
    If Kind = 5 Or Kind = 20 Then SizeOfKind = 8
    If SizeOfKind = 0 And Kind <> 8 Then Err.Raise ErrorNumbers.TypeMismatch
End Function

' Put #Number, Place, Value. In a Binary file the bytes of the value are written where the file
' stands or at byte Place: a number with its lowest byte first, True as two bytes of 255, and text
' as its bytes in UTF-8 with nothing before or after. In a Random file they are written at the
' start of a record, text after two bytes that hold its length, and what does not fit in a record
' is error 59.
Private Sub PutValue(ByVal Number As Long, ByVal Place As Long, ByVal Given As Boolean, ByVal Value As Variant)
    Dim Bytes() As Byte
    Dim Words() As Byte
    Dim Shown As String
    Dim Token As Long
    Dim Start As Long
    Dim RecordLength As Long
    Dim Kind As Long
    Dim Size As Long
    Dim First As Long
    Dim Whole As LongLong
    Dim Amount As Double
    Dim Flag As Boolean
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Value)
    Size = SizeOfKind(Kind)
    Token = PlaceFor(Number, Place, Given, True, Start, RecordLength)
    If Kind = 8 Then
        Shown = Value
        Text.ToUtf8 Shown, Words
        Size = BufferPrimitives.ByteStorageLength(Words)
        ' In a record the text follows two bytes that hold its length.
        If RecordLength > 0 Then First = 2
        If Size > LongMaximum - First Then Err.Raise ErrorNumbers.OutOfMemory
        If Size + First > 0 Then
            If Not BufferPrimitives.TryResizeBytes(Bytes, Size + First, False) Then Err.Raise ErrorNumbers.OutOfMemory
        End If
        If First = 2 Then Spread Size, Bytes, 0, 2
        If Size > 0 Then
            If Not BufferPrimitives.CopyByteRange(Words, 0, Bytes, First, Size) Then Err.Raise ErrorNumbers.OutOfMemory
        End If
        Size = Size + First
    Else
        If Not BufferPrimitives.TryResizeBytes(Bytes, Size, False) Then Err.Raise ErrorNumbers.OutOfMemory
        If Kind = 11 Then
            Flag = Value
            If Flag Then Whole = -1
        ElseIf Kind = 4 Then
            Amount = Value
            Call FloatPrimitives.TryToBits(Amount, FloatFormats.SingleBitWidth, Whole)
        ElseIf Kind = 5 Then
            Amount = Value
            Call FloatPrimitives.TryToBits(Amount, FloatFormats.DoubleBitWidth, Whole)
        Else
            Whole = Value
        End If
        Spread Whole, Bytes, 0, Size
    End If
    If RecordLength > 0 And Size > RecordLength Then Err.Raise ErrorNumbers.BadRecordLength
    SendBytes Token, Bytes, Size
    PlaceAfter Token, Start, Size, RecordLength
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Put #Number, , Value: where the file stands.
Public Sub PutNext(ByVal Number As Integer, ByVal Value As Variant)
    On Error GoTo Failed
    PutValue Number, 0, False, Value
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Put #Number, Place, Value: at byte Place of a Binary file or record Place of a Random file,
' counted from 1.
Public Sub PutAt(ByVal Number As Integer, ByVal Place As Long, ByVal Value As Variant)
    On Error GoTo Failed
    PutValue Number, Place, True, Value
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Reads Size bytes from the file into Bytes. What the file does not have stays zero.
Private Sub Receive(ByVal Token As Long, ByRef Bytes() As Byte, ByVal Size As Long)
    Dim Done As Long
    Dim Asked As Long
    Dim Count As Long
    Dim Failure As Long
    If Size = 0 Then Exit Sub
    If Not BufferPrimitives.TryResizeBytes(Bytes, Size, False) Then Err.Raise ErrorNumbers.OutOfMemory
    Do While Done < Size
        Asked = Size - Done
        If Asked > ChunkBytes Then Asked = ChunkBytes
        If Not FilePrimitives.TryRead(Token, Bytes, Done, Asked, Count, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
        If Count = 0 Then Exit Sub
        Done = Done + Count
    Loop
End Sub

' Get #Number, Place, variable: returns the value for the variable. Sample is the variable as it is,
' which tells how many bytes to read: as many as a number of its kind takes, and for text as many
' as the text in the variable has in UTF-8. In a Random file text is read as Put wrote it: two bytes
' that hold its length, then the text. Bytes past the end of the file are zero, and the file is
' moved past them all the same.
Private Function GetValue(ByVal Number As Long, ByVal Place As Long, ByVal Given As Boolean, ByVal Sample As Variant) As Variant
    Dim Bytes() As Byte
    Dim Lead() As Byte
    Dim Shown As String
    Dim Token As Long
    Dim Start As Long
    Dim RecordLength As Long
    Dim Kind As Long
    Dim Size As Long
    Dim Taken As Long
    Dim Whole As LongLong
    Dim Amount As Double
    Dim Flag As Boolean
    Dim Small As Long
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Sample)
    Size = SizeOfKind(Kind)
    Token = PlaceFor(Number, Place, Given, False, Start, RecordLength)
    If Kind = 8 Then
        If RecordLength > 0 Then
            Receive Token, Lead, 2
            Size = Gathered(Lead, 0, 2)
            If Size < 0 Then Size = Size + 65536
            If Size > RecordLength - 2 Then Err.Raise ErrorNumbers.BadRecordLength
            Taken = 2
        Else
            Shown = Sample
            Text.ToUtf8 Shown, Lead
            Size = BufferPrimitives.ByteStorageLength(Lead)
        End If
        Shown = ""
        Receive Token, Bytes, Size
        PlaceAfter Token, Start, Size + Taken, RecordLength
        If Size > 0 Then Shown = Text.FromUtf8(Bytes, 0, Size)
        GetValue = Shown
        Exit Function
    End If
    If RecordLength > 0 And Size > RecordLength Then Err.Raise ErrorNumbers.BadRecordLength
    Receive Token, Bytes, Size
    PlaceAfter Token, Start, Size, RecordLength
    If Kind = 17 Then
        Small = Bytes(0)
        GetValue = Small
        Exit Function
    End If
    Whole = Gathered(Bytes, 0, Size)
    If Kind = 11 Then
        Flag = Whole <> 0
        GetValue = Flag
    ElseIf Kind = 4 Then
        Call FloatPrimitives.TryFromBits(Whole, FloatFormats.SingleBitWidth, Amount)
        GetValue = Amount
    ElseIf Kind = 5 Then
        Call FloatPrimitives.TryFromBits(Whole, FloatFormats.DoubleBitWidth, Amount)
        GetValue = Amount
    Else
        GetValue = Whole
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Get #Number, , variable: where the file stands.
Public Function GetNext(ByVal Number As Integer, ByVal Sample As Variant) As Variant
    On Error GoTo Failed
    GetNext = GetValue(Number, 0, False, Sample)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Get #Number, Place, variable: at byte Place of a Binary file or record Place of a Random file,
' counted from 1.
Public Function GetAt(ByVal Number As Integer, ByVal Place As Long, ByVal Sample As Variant) As Variant
    On Error GoTo Failed
    GetAt = GetValue(Number, Place, True, Sample)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Seek #Number, Place: moves the file to byte Place, or in a Random file to record Place, counted
' from 1. A place below 1 is error 63.
Public Sub SeekTo(ByVal Number As Integer, ByVal Place As Long)
    Dim Token As Long
    Dim State As Long
    Dim Target As Long
    Dim RecordLength As Long
    Dim Position As Long
    Dim Failure As Long
    On Error GoTo Failed
    Token = TokenOf(Number)
    If Place < 1 Then Err.Raise ErrorNumbers.BadRecordNumber
    State = StateOf(Number)
    Target = Place - 1
    If State \ StateUnit = ForRandom Then
        RecordLength = State Mod StateUnit
        If Target > LongMaximum \ RecordLength Then Err.Raise ErrorNumbers.BadRecordNumber
        Target = Target * RecordLength
    End If
    If Not FilePrimitives.TryMove(Token, Target, 0, Position, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Seek(Number): the byte the next read or write is at, or in a Random file the record, counted
' from 1.
Public Function SeekPosition(ByVal Number As Integer) As Long
    Dim Token As Long
    Dim State As Long
    Dim Position As Long
    Dim Failure As Long
    On Error GoTo Failed
    Token = TokenOf(Number)
    State = StateOf(Number)
    If Not FilePrimitives.TryMove(Token, 0, 1, Position, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    If State \ StateUnit = ForRandom Then Position = Position \ (State Mod StateUnit)
    If Position = LongMaximum Then Err.Raise ErrorNumbers.Overflow
    SeekPosition = Position + 1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Loc(Number): in a Binary file the byte last read or written, in a Random file the record last
' read or written, and in a file open for Input, Output or Append the position in blocks of 128
' bytes, counted from 1 for Input.
Public Function Loc(ByVal Number As Integer) As Long
    Dim Token As Long
    Dim Purpose As Long
    Dim State As Long
    Dim Position As Long
    Dim Failure As Long
    On Error GoTo Failed
    Token = TokenOf(Number)
    State = StateOf(Number)
    Purpose = State \ StateUnit
    If Not FilePrimitives.TryMove(Token, 0, 1, Position, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    If Purpose = ForRandom Then
        Position = Position \ (State Mod StateUnit)
    ElseIf Purpose = ForInput Then
        Position = Position \ SequentialBlock + 1
    ElseIf Purpose < ForBinary Then
        Position = Position \ SequentialBlock
    End If
    Loc = Position
    Exit Function
Failed:
    Err.Raise Err.Number
End Function
