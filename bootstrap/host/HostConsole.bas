Attribute VB_Name = "HostConsole"
' The compiler's standard output and error (VB6 host, Target-Design 5.6).
' Text goes to a console with WriteConsoleW (M10), so every character shows;
' to a pipe or a file it goes as UTF-8. A stream that is missing or fails is
' ignored: a message that cannot be shown must not stop the compiler.
Option Explicit

Private Declare Function GetStdHandle Lib "kernel32" (ByVal Which As Long) As Long
Private Declare Function GetConsoleMode Lib "kernel32" (ByVal Console As Long, ByRef Mode As Long) As Long
Private Declare Function WriteConsoleW Lib "kernel32" (ByVal Console As Long, ByVal Text As Long, ByVal Count As Long, ByRef Written As Long, ByVal Reserved As Long) As Long
Private Declare Function WriteFile Lib "kernel32" (ByVal File As Long, ByRef Buffer As Byte, ByVal Count As Long, ByRef Written As Long, ByVal Overlapped As Long) As Long
Private Declare Function ReadFile Lib "kernel32" (ByVal File As Long, ByRef Buffer As Byte, ByVal Count As Long, ByRef Done As Long, ByVal Overlapped As Long) As Long
Private Declare Function GetConsoleProcessList Lib "kernel32" (ByRef List As Long, ByVal Count As Long) As Long

Private Const StandardInput As Long = -10
Private Const StandardOutput As Long = -11
Private Const StandardError As Long = -12
' Older consoles refuse very long single writes, so text goes in pieces.
Private Const ConsolePiece As Long = 8192

' Writes Text to standard output as it is; the caller adds line ends.
Public Sub WriteOut(Text As String)
    WriteStream StandardOutput, Text
End Sub

' Writes Text to standard error as it is; the caller adds line ends.
Public Sub WriteError(Text As String)
    WriteStream StandardError, Text
End Sub

' Writes Text to one standard stream: to a console as UTF-16, to anything
' else as UTF-8.
Private Sub WriteStream(ByVal Which As Long, Text As String)
    Dim Handle As Long
    Dim Mode As Long
    Dim Written As Long
    Dim Position As Long
    Dim Piece As String
    Dim Bytes() As Byte
    Dim Count As Long
    Dim Code As Long
    If Len(Text) = 0 Then Exit Sub
    Handle = GetStdHandle(Which)
    If Handle = 0 Or Handle = -1 Then Exit Sub
    If GetConsoleMode(Handle, Mode) <> 0 Then
        Position = 1
        Do While Position <= Len(Text)
            Piece = Mid$(Text, Position, ConsolePiece)
            ' A piece never ends between the two halves of a surrogate pair,
            ' which the console would show as two replacement characters. AscW
            ' is signed; And &HFFFF& gives the code unit from 0 to 65535.
            If Len(Piece) > 1 And Len(Piece) = ConsolePiece Then
                Code = AscW(Right$(Piece, 1)) And &HFFFF&
                If Code >= &HD800& And Code <= &HDBFF& Then Piece = Left$(Piece, Len(Piece) - 1)
            End If
            If WriteConsoleW(Handle, StrPtr(Piece), Len(Piece), Written, 0) = 0 Then Exit Sub
            Position = Position + Len(Piece)
        Loop
    Else
        HostText.EncodeUtf8 Text, Bytes, Count
        Position = 0
        Do While Position < Count
            If WriteFile(Handle, Bytes(Position), Count - Position, Written, 0) = 0 Then Exit Sub
            If Written <= 0 Then Exit Sub
            Position = Position + Written
        Loop
    End If
End Sub

' When the program has a console of its own (it was started by double-click,
' not from a prompt), waits for Enter so that the window stays open and its
' text can be read. Nothing waits when input does not come from a console.
Public Sub WaitIfOwnConsole()
    Dim Processes(0 To 3) As Long
    Dim Mode As Long
    Dim Handle As Long
    Dim Buffer(0 To 255) As Byte
    Dim Done As Long
    If GetConsoleProcessList(Processes(0), 4) <> 1 Then Exit Sub
    Handle = GetStdHandle(StandardInput)
    If Handle = 0 Or Handle = -1 Then Exit Sub
    If GetConsoleMode(Handle, Mode) = 0 Then Exit Sub
    WriteOut "Press Enter to close this window." & vbCrLf
    ReadFile Handle, Buffer(0), 256, Done, 0
End Sub
