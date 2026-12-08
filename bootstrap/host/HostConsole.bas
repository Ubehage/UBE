Attribute VB_Name = "HostConsole"
' Console output of the VB6 host: UTF-16 to a console window, UTF-8 to a pipe
' or a file.
Option Explicit

Private Declare Function GetStdHandle Lib "kernel32" (ByVal Which As Long) As Long
Private Declare Function GetFileType Lib "kernel32" (ByVal Handle As Long) As Long
Private Declare Function WriteConsoleW Lib "kernel32" (ByVal Handle As Long, ByVal Buffer As Long, ByVal Count As Long, Written As Long, ByVal Reserved As Long) As Long
Private Declare Function WriteFile Lib "kernel32" (ByVal Handle As Long, Buffer As Any, ByVal Count As Long, Written As Long, ByVal Overlapped As Long) As Long

Private Const StandardOutput As Long = -11
Private Const StandardError As Long = -12
Private Const FileTypeCharacter As Long = 2

Public Sub WriteOut(Text As String)
    WriteTo StandardOutput, Text
End Sub

Public Sub WriteError(Text As String)
    WriteTo StandardError, Text
End Sub

Private Sub WriteTo(ByVal Which As Long, Text As String)
    Dim Handle As Long
    Dim Written As Long
    Dim Bytes() As Byte
    Dim Count As Long
    If Len(Text) = 0 Then Exit Sub
    Handle = GetStdHandle(Which)
    If Handle = 0 Or Handle = -1 Then Exit Sub
    If GetFileType(Handle) = FileTypeCharacter Then
        WriteConsoleW Handle, StrPtr(Text), Len(Text), Written, 0
    Else
        HostText.EncodeUtf8 Text, Bytes, Count
        If Count > 0 Then WriteFile Handle, Bytes(0), Count, Written, 0
    End If
End Sub
