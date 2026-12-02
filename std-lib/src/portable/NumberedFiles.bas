Attribute VB_Name = "NumberedFiles"
' The files a program opens by number, as the Open, Close and Line Input # statements of Visual
' Basic do. The compiler turns each of those statements into a call of a procedure of this module.
' The runtime keeps which number names which file (FilePrimitives.TryExchangeNumber), so this
' module keeps nothing between calls and every thread of a program sees the same numbers.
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

' Open Path For Input As #Number. The number must be free (error 55) and from 1 to 512 (error 52).
Public Sub OpenInput(ByVal Path As String, ByVal Number As Integer)
    Dim Bytes() As Byte
    Dim Wanted As Long
    Dim Token As Long
    Dim Length As Long
    Dim Failure As Long
    Dim Found As Long
    Dim Problem As Long
    On Error GoTo Failed
    Wanted = Number
    If Wanted < 1 Or Wanted > HighestNumber Then Err.Raise ErrorNumbers.BadFileNameOrNumber
    If Not FilePrimitives.TryExchangeNumber(Wanted, 0, 0, Found) Then Err.Raise ErrorNumbers.FileAlreadyOpen
    Text.ToUtf8 Path, Bytes
    If BufferPrimitives.ByteStorageLength(Bytes) = 0 Then Err.Raise ErrorNumbers.PathFileAccessError
    If Not FilePrimitives.TryOpen(Bytes, LongMaximum, Token, Length, Failure) Then
        Problem = ErrorNumbers.BadFileNameOrNumber
        If Failure <> FileFailures.InvalidPath Then Problem = OpenError(Bytes)
        If Failure = FileFailures.AllocationFailed Then Problem = ErrorNumbers.OutOfMemory
        Err.Raise Problem
    End If
    ' Another thread may have taken the number since it was looked at.
    If Not FilePrimitives.TryExchangeNumber(Wanted, 0, Token, Found) Then
        Call FilePrimitives.TryClose(Token, Failure)
        Err.Raise ErrorNumbers.FileAlreadyOpen
    End If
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
' a Ctrl-Z byte.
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
    If Not FilePrimitives.TryRead(Token, One, 0, 1, Count, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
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
' at the end of the file.
Private Function Fill(ByVal Token As Long, ByRef Buffer() As Byte, ByRef Used As Long) As Boolean
    Dim Capacity As Long
    Dim Count As Long
    Dim Failure As Long
    Capacity = BufferPrimitives.ByteStorageLength(Buffer)
    If Capacity - Used < BlockBytes Then
        If Capacity > (LongMaximum - BlockBytes) \ 2 Then Err.Raise ErrorNumbers.OutOfMemory
        If Not BufferPrimitives.TryResizeBytes(Buffer, Capacity + Capacity + BlockBytes, True) Then Err.Raise ErrorNumbers.OutOfMemory
    End If
    If Not FilePrimitives.TryRead(Token, Buffer, Used, BlockBytes, Count, Failure) Then Err.Raise ErrorNumbers.DeviceIOError
    Used = Used + Count
    Fill = Count > 0
End Function

' Line Input #Number, Result. A line ends at a carriage return, with the line feed after it when
' there is one; a line feed alone is part of the line. The last line needs no end. A Ctrl-Z byte ends
' the file. Error 62 when nothing is left to read. The file's bytes are read as UTF-8.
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
