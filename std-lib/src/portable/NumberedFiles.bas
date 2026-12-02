Attribute VB_Name = "NumberedFiles"
' The files a program opens by number, as the Open, Close, Line Input # and Print # statements of
' Visual Basic do. The compiler turns each of those statements into a call of a procedure of this module.
' The runtime keeps which number names which file (FilePrimitives.TryExchangeNumber) and one state
' cell for each number (FilePrimitives.TryExchangeNumberState), where this module keeps how many
' characters stand on the line being written. So this module keeps nothing between calls itself and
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

' The width of a print zone: a comma in Print # goes to the next column that is a multiple of it.
Private Const ZoneWidth As Long = 14

' What a file is opened for.
Private Const ForInput As Long = 0
Private Const ForOutput As Long = 1
Private Const ForAppend As Long = 2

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

' Opens Path on Number for reading (ForInput), for writing from empty (ForOutput) or for writing after
' what the file holds (ForAppend). The number must be free (error 55) and from 1 to 512 (error 52);
' it is looked at before the path. A file that is open in a way that does not allow this is error 55.
Private Sub OpenOn(ByVal Path As String, ByVal Number As Long, ByVal Purpose As Long)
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
    If Purpose = ForInput Then
        Opened = FilePrimitives.TryOpen(Bytes, LongMaximum, Token, Length, Failure)
    Else
        If Purpose = ForAppend Then Keep = 1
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
    SetColumn Number, 0
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Input As #Number.
Public Sub OpenInput(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForInput
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Output As #Number. The file is made when it is not there and emptied when it is.
Public Sub OpenOutput(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForOutput
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Open Path For Append As #Number. The file is made when it is not there, and writing starts at its
' end.
Public Sub OpenAppend(ByVal Path As String, ByVal Number As Integer)
    On Error GoTo Failed
    OpenOn Path, Number, ForAppend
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
' a Ctrl-Z byte, or the file is open for writing.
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

' How many characters stand on the line the number is writing.
Private Function ColumnOf(ByVal Number As Long) As Long
    Dim Found As Long
    Call FilePrimitives.TryExchangeNumberState(Number, 0, 0, Found)
    ColumnOf = Found
End Function

' Records how many characters stand on the line the number is writing.
Private Sub SetColumn(ByVal Number As Long, ByVal Column As Long)
    Dim Found As Long
    Call FilePrimitives.TryExchangeNumberState(Number, ColumnOf(Number), Column, Found)
End Sub

' Writes the first Count bytes of Bytes to the number and counts the characters into its column; a
' carriage return starts the count again. A number that is not open is error 52, and
' one that is open for reading is error 54, also when Count is zero.
Private Sub WriteBytes(ByVal Number As Long, ByRef Bytes() As Byte, ByVal Count As Long)
    Dim None(0 To 0) As Byte
    Dim Token As Long
    Dim Done As Long
    Dim Written As Long
    Dim Failure As Long
    Dim Column As Long
    Dim Index As Long
    Dim Accepted As Boolean
    On Error GoTo Failed
    Token = TokenOf(Number)
    Do
        If Count = 0 Then
            Accepted = FilePrimitives.TryWrite(Token, None, 0, 0, Written, Failure)
        Else
            Accepted = FilePrimitives.TryWrite(Token, Bytes, Done, Count - Done, Written, Failure)
        End If
        If Not Accepted Then
            If Failure = FileFailures.InvalidToken Then Err.Raise ErrorNumbers.BadFileMode
            Err.Raise ErrorNumbers.DeviceIOError
        End If
        If Written = 0 And Count > 0 Then Err.Raise ErrorNumbers.DeviceIOError
        Done = Done + Written
    Loop While Done < Count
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
' negative, a space before it. Text, True and False are written as they are. The text is written as
' UTF-8.
Public Sub PrintValue(ByVal Number As Integer, ByVal Value As Variant)
    Dim Bytes() As Byte
    Dim Shown As String
    Dim Kind As Long
    Dim Count As Long
    Dim Numeric As Boolean
    On Error GoTo Failed
    Kind = VariantPrimitives.GetTag(Value)
    If Kind <> 0 Then Shown = Value
    Text.ToUtf8 Shown, Bytes
    Count = BufferPrimitives.ByteStorageLength(Bytes)
    Numeric = (Kind >= 2 And Kind <= 6) Or Kind = 14 Or Kind = 17 Or Kind = 20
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
